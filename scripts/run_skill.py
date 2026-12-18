#!/usr/bin/env python3
"""Python runner and input validator for fnt-momo-zalopay-aio-checkout."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "404",
  "slug": "fnt-momo-zalopay-aio-checkout",
  "title": "Tích hợp thanh toán ví điện tử MoMo và ZaloPay cho Web/App",
  "description": "Thiết kế kiến trúc tích hợp thanh toán ví điện tử MoMo (All-in-One Payment API v2) và ZaloPay (Create Order API v2), xử lý chữ ký HMAC-SHA256, deeplink/app-to-app trên mobile và callback IPN an toàn.",
  "category": "Tích hợp Web/App & Fintech Việt Nam",
  "language": "vi",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Thông tin đối tác MoMo",
      "detail": "partnerCode, accessKey, secretKey (cho UAT và Production), redirectUrl và ipnUrl."
    },
    {
      "field": "Thông tin đối tác ZaloPay",
      "detail": "app_id, key1 (ký request tạo đơn), key2 (xác minh callback) và callback_url."
    },
    {
      "field": "Thông tin đơn hàng & thiết bị",
      "detail": "orderId/app_trans_id duy nhất, số tiền VND, mô tả đơn, nền tảng gọi (web desktop, mobile web hay native app)."
    },
    {
      "field": "Cấu hình thời gian hết hạn",
      "detail": "expire_duration_seconds (thường 900 giây = 15 phút) để tự động hủy phiên giao dịch treo."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Thiết kế giao diện Payment Adapter thống nhất",
      "actions": [
        "Định nghĩa interface chung gồm createPayment(), verifyCallback(), queryStatus() và refund() cho cả MoMoAdapter và ZaloPayAdapter.",
        "Ánh xạ mã trạng thái riêng của từng ví về trạng thái chuẩn nội bộ (PENDING, SUCCEEDED, FAILED, EXPIRED, REFUNDED)."
      ]
    },
    {
      "stepTitle": "Triển khai tạo giao dịch MoMo AIO v2",
      "actions": [
        "Tạo chuỗi rawSignature đúng thứ tự trường quy định của MoMo (accessKey, amount, extraData, ipnUrl, orderId, orderInfo, partnerCode, redirectUrl, requestId, requestType) và ký HMAC-SHA256 bằng secretKey.",
        "Gửi POST đến endpoint /v2/gateway/api/create, nhận về payUrl (web), deeplink (app) hoặc qrCodeUrl để điều hướng khách hàng."
      ]
    },
    {
      "stepTitle": "Triển khai tạo giao dịch ZaloPay v2",
      "actions": [
        "Sinh app_trans_id theo định dạng bắt buộc YYMMDD_xxxx (theo múi giờ Việt Nam GMT+7) và nhúng thông tin item/embed_data dạng chuỗi JSON.",
        "Tính mac = HMAC-SHA256(key1, app_id|app_trans_id|app_user|amount|app_time|embed_data|item) và gửi request tạo order_url."
      ]
    },
    {
      "stepTitle": "Xử lý Callback / IPN từ MoMo và ZaloPay",
      "actions": [
        "Với MoMo IPN: kiểm tra signature HMAC-SHA256 và resultCode === 0, đối chiếu amount và orderId trong DB trước khi chốt đơn, trả HTTP 204 hoặc 200.",
        "Với ZaloPay Callback: tính lại mac từ trường data bằng key2, so sánh với trường mac gửi lên; nếu hợp lệ và khớp đơn hàng thì trả { return_code: 1, return_message: 'success' }."
      ]
    },
    {
      "stepTitle": "Xử lý Deep-link trên Mobile và Cron đối soát trạng thái",
      "actions": [
        "Trên thiết bị di động, ưu tiên mở deeplink (momo:// hoặc zalopay://) kèm universal link fallback để chuyển thẳng sang app ví.",
        "Chạy tác vụ query status sau 5-15 phút cho các giao dịch chưa nhận được callback để đảm bảo đồng bộ trạng thái 100%."
      ]
    }
  ],
  "rules": [
    "ZaloPay app_trans_id bắt buộc bắt đầu bằng ngày hiện tại GMT+7 theo mẫu YYMMDD_ (ví dụ 261217_ORD1001), tối đa 40 ký tự.",
    "ZaloPay dùng 2 khóa tách biệt: key1 để ký request đi, key2 để xác minh callback về; tuyệt đối không dùng nhầm khóa.",
    "MoMo yêu cầu response IPN trong thời gian timeout ngắn; chỉ trả HTTP 200/204 sau khi đã ghi nhận trạng thái an toàn vào DB."
  ],
  "pitfalls": [
    "Dùng sai khóa key1 thay cho key2 khi xác minh callback ZaloPay khiến mọi giao dịch hợp lệ đều bị báo sai chữ ký.",
    "Sinh app_trans_id theo giờ UTC thay vì GMT+7 khiến giao dịch lúc 00:00 - 07:00 sáng bị ZaloPay từ chối vì sai ngày.",
    "Không hỗ trợ fallback từ deeplink sang payUrl trên trình duyệt desktop hoặc thiết bị chưa cài app ví."
  ],
  "checklist": [
    "PaymentService với MoMoAdapter và ZaloPayAdapter hỗ trợ đầy đủ create, callback, query, refund.",
    "Bảng lưu payment_attempts lưu vết requestId, app_trans_id, raw callback và mã lỗi từng ví.",
    "Cấu hình xử lý redirect về ứng dụng (Universal Links / App Links) sau khi thanh toán xong trên mobile.",
    "Bộ test sandbox xác nhận đủ luồng thành công, hủy, hết hạn và hoàn tiền."
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
