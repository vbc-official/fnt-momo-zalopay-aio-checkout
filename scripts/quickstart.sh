#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="404"
SKILL_SLUG="fnt-momo-zalopay-aio-checkout"
REPO_URL="https://github.com/vbc-official/fnt-momo-zalopay-aio-checkout.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Thông tin đối tác MoMo" "partnerCode, accessKey, secretKey (cho UAT và Production), redirectUrl và ipnUrl."
  printf '  - %s: %s\n' "Thông tin đối tác ZaloPay" "app_id, key1 (ký request tạo đơn), key2 (xác minh callback) và callback_url."
  printf '  - %s: %s\n' "Thông tin đơn hàng & thiết bị" "orderId/app_trans_id duy nhất, số tiền VND, mô tả đơn, nền tảng gọi (web desktop, mobile web hay native app)."
  printf '  - %s: %s\n' "Cấu hình thời gian hết hạn" "expire_duration_seconds (thường 900 giây = 15 phút) để tự động hủy phiên giao dịch treo."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] PaymentService với MoMoAdapter và ZaloPayAdapter hỗ trợ đầy đủ create, callback, query, refund."
  printf '%s\n' "2. [ ] Bảng lưu payment_attempts lưu vết requestId, app_trans_id, raw callback và mã lỗi từng ví."
  printf '%s\n' "3. [ ] Cấu hình xử lý redirect về ứng dụng (Universal Links / App Links) sau khi thanh toán xong trên mobile."
  printf '%s\n' "4. [ ] Bộ test sandbox xác nhận đủ luồng thành công, hủy, hết hạn và hoàn tiền."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --playbook)
    printf 'Workflow Playbook for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. Thiết kế giao diện Payment Adapter thống nhất"
  printf '   - %s\n' "Định nghĩa interface chung gồm createPayment(), verifyCallback(), queryStatus() và refund() cho cả MoMoAdapter và ZaloPayAdapter."
  printf '   - %s\n' "Ánh xạ mã trạng thái riêng của từng ví về trạng thái chuẩn nội bộ (PENDING, SUCCEEDED, FAILED, EXPIRED, REFUNDED)."
  printf '%s\n' "2. Triển khai tạo giao dịch MoMo AIO v2"
  printf '   - %s\n' "Tạo chuỗi rawSignature đúng thứ tự trường quy định của MoMo (accessKey, amount, extraData, ipnUrl, orderId, orderInfo, partnerCode, redirectUrl, requestId, requestType) và ký HMAC-SHA256 bằng secretKey."
  printf '   - %s\n' "Gửi POST đến endpoint /v2/gateway/api/create, nhận về payUrl (web), deeplink (app) hoặc qrCodeUrl để điều hướng khách hàng."
  printf '%s\n' "3. Triển khai tạo giao dịch ZaloPay v2"
  printf '   - %s\n' "Sinh app_trans_id theo định dạng bắt buộc YYMMDD_xxxx (theo múi giờ Việt Nam GMT+7) và nhúng thông tin item/embed_data dạng chuỗi JSON."
  printf '   - %s\n' "Tính mac = HMAC-SHA256(key1, app_id|app_trans_id|app_user|amount|app_time|embed_data|item) và gửi request tạo order_url."
  printf '%s\n' "4. Xử lý Callback / IPN từ MoMo và ZaloPay"
  printf '   - %s\n' "Với MoMo IPN: kiểm tra signature HMAC-SHA256 và resultCode === 0, đối chiếu amount và orderId trong DB trước khi chốt đơn, trả HTTP 204 hoặc 200."
  printf '   - %s\n' "Với ZaloPay Callback: tính lại mac từ trường data bằng key2, so sánh với trường mac gửi lên; nếu hợp lệ và khớp đơn hàng thì trả { return_code: 1, return_message: 'success' }."
  printf '%s\n' "5. Xử lý Deep-link trên Mobile và Cron đối soát trạng thái"
  printf '   - %s\n' "Trên thiết bị di động, ưu tiên mở deeplink (momo:// hoặc zalopay://) kèm universal link fallback để chuyển thẳng sang app ví."
  printf '   - %s\n' "Chạy tác vụ query status sau 5-15 phút cho các giao dịch chưa nhận được callback để đảm bảo đồng bộ trạng thái 100%."
    printf '\nRules & Guardrails:\n'
  printf '  * %s\n' "ZaloPay app_trans_id bắt buộc bắt đầu bằng ngày hiện tại GMT+7 theo mẫu YYMMDD_ (ví dụ 261217_ORD1001), tối đa 40 ký tự."
  printf '  * %s\n' "ZaloPay dùng 2 khóa tách biệt: key1 để ký request đi, key2 để xác minh callback về; tuyệt đối không dùng nhầm khóa."
  printf '  * %s\n' "MoMo yêu cầu response IPN trong thời gian timeout ngắn; chỉ trả HTTP 200/204 sau khi đã ghi nhận trạng thái an toàn vào DB."
    ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
