# Tích hợp thanh toán ví điện tử MoMo và ZaloPay cho Web/App

> **Nhóm chuyên môn:** Tích hợp Web/App & Fintech Việt Nam | **Kho độc lập:** `vbc-official/fnt-momo-zalopay-aio-checkout` | **Giấy phép:** MIT

Thiết kế kiến trúc tích hợp thanh toán ví điện tử MoMo (All-in-One Payment API v2) và ZaloPay (Create Order API v2), xử lý chữ ký HMAC-SHA256, deeplink/app-to-app trên mobile và callback IPN an toàn.

---

## 1. Chức năng cốt lõi của Skill

Skill này giúp AI Agent và người dùng thực hiện trọn vẹn nghiệp vụ **Tích hợp thanh toán ví điện tử MoMo và ZaloPay cho Web/App** theo quy trình chuẩn hóa:
1. **Kiểm tra & thu thập đủ đầu vào bắt buộc:** Tự động rà soát 4 trường dữ liệu đầu vào trước khi xử lý.
2. **Thực thi theo quy trình 5 bước chuẩn:** Dẫn dắt từng bước từ phân tích điều kiện, áp dụng căn cứ pháp lý đến hoàn thiện hồ sơ/kết quả đầu ra.
3. **Kiểm soát rủi ro & nghiệm thu:** Áp dụng các quy tắc kiểm soát bắt buộc, cảnh báo lỗi thường gặp và xuất checklist nghiệm thu 4 điểm.

## 2. Khi nào kích hoạt & Câu lệnh gọi mẫu

- Cần bổ sung phương thức thanh toán ví điện tử MoMo và ZaloPay cho website, mobile web hoặc ứng dụng di động iOS/Android.
- Cần chuẩn hóa lớp Payment Gateway Abstraction để gọi chung nhiều ví điện tử khác nhau mà không làm rối code nghiệp vụ đơn hàng.
- Cần xử lý luồng chuyển ứng dụng (App-to-App / Deeplink) trên điện thoại và quay lại app mượt mà sau khi thanh toán.

**Ví dụ câu lệnh gọi AI Agent (Prompt mẫu):**
- *"Áp dụng skill `fnt-momo-zalopay-aio-checkout` để thực hiện: Tích hợp thanh toán ví điện tử MoMo và ZaloPay cho Web/App."*
- *"Kiểm tra dữ liệu đầu vào và lập checklist nghiệm thu cho nghiệp vụ Tích hợp thanh toán ví điện tử MoMo và ZaloPay cho Web/App."*
- *"Hướng dẫn chi tiết từng bước và cảnh báo lỗi thường gặp khi làm Tích hợp thanh toán ví điện tử MoMo và ZaloPay cho Web/App."*

## 3. Căn cứ pháp lý & Chuẩn nghiệp vụ

- Đặc tả kỹ thuật MoMo Payment API v2 (captureWallet / payWithMethod) ký bằng HMAC-SHA256 với secretKey.
- Đặc tả kỹ thuật ZaloPay Gateway API v2 (mac tạo bằng HMAC-SHA256 với key1 cho request và key2 để xác minh callback).
- Quy định về giao dịch thanh toán trung gian và đối soát hoàn tiền (Refund API) của Ngân hàng Nhà nước Việt Nam.

## 4. Dữ liệu đầu vào cần chuẩn bị

| Trường dữ liệu | Mô tả & Yêu cầu cụ thể |
| :--- | :--- |
| **Thông tin đối tác MoMo** | partnerCode, accessKey, secretKey (cho UAT và Production), redirectUrl và ipnUrl. |
| **Thông tin đối tác ZaloPay** | app_id, key1 (ký request tạo đơn), key2 (xác minh callback) và callback_url. |
| **Thông tin đơn hàng & thiết bị** | orderId/app_trans_id duy nhất, số tiền VND, mô tả đơn, nền tảng gọi (web desktop, mobile web hay native app). |
| **Cấu hình thời gian hết hạn** | expire_duration_seconds (thường 900 giây = 15 phút) để tự động hủy phiên giao dịch treo. |

**Mẫu JSON đầu vào (`input.json`):**
```json
{
  "Thông tin đối tác MoMo": "<partnerCode, accessKey, secretKey (cho UAT và Pr>",
  "Thông tin đối tác ZaloPay": "<app_id, key1 (ký request tạo đơn), key2 (xác min>",
  "Thông tin đơn hàng & thiết bị": "<orderId/app_trans_id duy nhất, số tiền VND, mô t>",
  "Cấu hình thời gian hết hạn": "<expire_duration_seconds (thường 900 giây = 15 ph>"
}
```

## 5. Quy trình thực hiện chi tiết từng bước

### Bước 1: Thiết kế giao diện Payment Adapter thống nhất
  - Định nghĩa interface chung gồm createPayment(), verifyCallback(), queryStatus() và refund() cho cả MoMoAdapter và ZaloPayAdapter.
  - Ánh xạ mã trạng thái riêng của từng ví về trạng thái chuẩn nội bộ (PENDING, SUCCEEDED, FAILED, EXPIRED, REFUNDED).

### Bước 2: Triển khai tạo giao dịch MoMo AIO v2
  - Tạo chuỗi rawSignature đúng thứ tự trường quy định của MoMo (accessKey, amount, extraData, ipnUrl, orderId, orderInfo, partnerCode, redirectUrl, requestId, requestType) và ký HMAC-SHA256 bằng secretKey.
  - Gửi POST đến endpoint /v2/gateway/api/create, nhận về payUrl (web), deeplink (app) hoặc qrCodeUrl để điều hướng khách hàng.

### Bước 3: Triển khai tạo giao dịch ZaloPay v2
  - Sinh app_trans_id theo định dạng bắt buộc YYMMDD_xxxx (theo múi giờ Việt Nam GMT+7) và nhúng thông tin item/embed_data dạng chuỗi JSON.
  - Tính mac = HMAC-SHA256(key1, app_id|app_trans_id|app_user|amount|app_time|embed_data|item) và gửi request tạo order_url.

### Bước 4: Xử lý Callback / IPN từ MoMo và ZaloPay
  - Với MoMo IPN: kiểm tra signature HMAC-SHA256 và resultCode === 0, đối chiếu amount và orderId trong DB trước khi chốt đơn, trả HTTP 204 hoặc 200.
  - Với ZaloPay Callback: tính lại mac từ trường data bằng key2, so sánh với trường mac gửi lên; nếu hợp lệ và khớp đơn hàng thì trả { return_code: 1, return_message: 'success' }.

### Bước 5: Xử lý Deep-link trên Mobile và Cron đối soát trạng thái
  - Trên thiết bị di động, ưu tiên mở deeplink (momo:// hoặc zalopay://) kèm universal link fallback để chuyển thẳng sang app ví.
  - Chạy tác vụ query status sau 5-15 phút cho các giao dịch chưa nhận được callback để đảm bảo đồng bộ trạng thái 100%.

## 6. Công thức, Định mức & Quy tắc kiểm soát

- ZaloPay app_trans_id bắt buộc bắt đầu bằng ngày hiện tại GMT+7 theo mẫu YYMMDD_ (ví dụ 261217_ORD1001), tối đa 40 ký tự.
- ZaloPay dùng 2 khóa tách biệt: key1 để ký request đi, key2 để xác minh callback về; tuyệt đối không dùng nhầm khóa.
- MoMo yêu cầu response IPN trong thời gian timeout ngắn; chỉ trả HTTP 200/204 sau khi đã ghi nhận trạng thái an toàn vào DB.

## 7. Lỗi thường gặp & Checklist nghiệm thu

### Lỗi thực tế cần tránh
- [!] Dùng sai khóa key1 thay cho key2 khi xác minh callback ZaloPay khiến mọi giao dịch hợp lệ đều bị báo sai chữ ký.
- [!] Sinh app_trans_id theo giờ UTC thay vì GMT+7 khiến giao dịch lúc 00:00 - 07:00 sáng bị ZaloPay từ chối vì sai ngày.
- [!] Không hỗ trợ fallback từ deeplink sang payUrl trên trình duyệt desktop hoặc thiết bị chưa cài app ví.

### Checklist đầu ra bắt buộc
- [ ] PaymentService với MoMoAdapter và ZaloPayAdapter hỗ trợ đầy đủ create, callback, query, refund.
- [ ] Bảng lưu payment_attempts lưu vết requestId, app_trans_id, raw callback và mã lỗi từng ví.
- [ ] Cấu hình xử lý redirect về ứng dụng (Universal Links / App Links) sau khi thanh toán xong trên mobile.
- [ ] Bộ test sandbox xác nhận đủ luồng thành công, hủy, hết hạn và hoàn tiền.

## 8. Hướng dẫn Cài đặt & Cấu trúc Kho

### Cài đặt trực tiếp vào dự án / công cụ AI
```bash
git clone https://github.com/vbc-official/fnt-momo-zalopay-aio-checkout.git
```

- **Antigravity Plugin:** chép thư mục này vào `%USERPROFILE%\.gemini\config\plugins\fnt-momo-zalopay-aio-checkout` (Windows) hoặc `~/.gemini/config/plugins/fnt-momo-zalopay-aio-checkout` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** chép `skills/fnt-momo-zalopay-aio-checkout/` vào `.agents/skills/fnt-momo-zalopay-aio-checkout` hoặc `.claude/skills/fnt-momo-zalopay-aio-checkout`.

### Cấu trúc tệp trong Repository
```text
fnt-momo-zalopay-aio-checkout/
├── SKILL.md                              # Hướng dẫn chuẩn cho AI Agent (YAML + 6 mục)
├── skills/fnt-momo-zalopay-aio-checkout/SKILL.md         # Bản tương thích Plugin/Agents
├── plugin.json                           # Metadata Antigravity Plugin
├── README.md                             # Tài liệu hướng dẫn đầy đủ
└── assets/icon.svg
```

## Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
