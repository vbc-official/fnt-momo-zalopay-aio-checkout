import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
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
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
