# Plan: app theo đề xuất "Furama Dining House" (điểm, voucher, hộ chiếu, Smart Dining, trò chơi)

Nguồn: `Furama_Dining_House_App_Proposal.docx` (gửi ngày 2026-12-18). Plan này đối chiếu đề xuất với code đang có. Mỗi giai đoạn tự chạy được và có công tắc riêng, như chương trình thành viên ở migration 018.

## 1. Đề xuất so với cái đang có

| Đề xuất | Đang có | Còn thiếu |
|---|---|---|
| Một tài khoản, thẻ QR, hạng | Đăng nhập bằng mã email, thẻ QR, 4 hạng **theo số lần ghé**, quà theo hạng (`lib/server/member/*`, migration 018) | Hạng **theo chi tiêu** 12 tháng, hệ số điểm |
| Ví điểm FP, tích điểm theo hóa đơn | Lễ tân quét QR ghi một lần ghé (`/admin/check-in`), không có số tiền | Sổ điểm, mã hóa đơn, số tiền, hạn 12 tháng, thu hồi khi hoàn tiền |
| Đổi thưởng, ví voucher | Quà theo hạng, dùng một lần tại quầy (`member_rewards`) | Danh mục đổi điểm, voucher có mã, hạn 30 ngày |
| Hộ chiếu ẩm thực (1 dấu/thương hiệu) | Lần ghé gắn với từng chi nhánh | Khái niệm **thương hiệu** (The Fan ở hai nơi là một dấu) |
| Smart Budget, gợi ý cá nhân | Danh sách nhà hàng, ẩm thực, "Hôm nay" | **Thực đơn có giá theo chi nhánh**: chưa có trong hệ thống |
| Trợ lý AI | `lib/server/ai/chat.ts` + `/api/app/chat` + màn chat của app, đang tắt | Công cụ tra thực đơn, bộ câu hỏi đánh giá |
| Đặt bàn | Có, theo chi nhánh | Form **đặt đoàn** gửi Sales |
| Tự động hóa, hộp thư trong app | Cron hằng ngày (`/api/cron/daily`), outbox email | Quà chào mừng/sinh nhật, win-back, nhắc điểm, hộp thư |
| Điểm danh, nhiệm vụ, vòng quay | Không | Toàn bộ |

## 2. Ba thứ chặn, không phải code

1. **Hóa đơn.** Điểm, hạng theo chi tiêu, hộ chiếu, nhiệm vụ có giao dịch đều cần số tiền hóa đơn đã xác thực. Chưa biết POS là hệ thống nào và có API không. Đề xuất đã có đường thay thế: nhân viên nhập mã hóa đơn, Finance đối soát hằng ngày. Plan dùng đường này trước.
2. **Thực đơn có giá theo chi nhánh** (giá, khẩu phần, giờ bán, tình trạng, nhãn chay/cay, dị ứng đã xác thực). Smart Budget, trợ lý AI và gợi ý món đều đứng trên dữ liệu này. F&B phải cung cấp, nên bắt đầu thu ngay vì mất thời gian nhất.
3. **Duyệt chính sách:** Finance duyệt tỷ lệ điểm, ngưỡng hạng, giá trị voucher. Luật sư xem thể lệ, đặc biệt vòng quay có tính may rủi (có thể phải đăng ký khuyến mại) và quà bia.

## 3. Các giai đoạn (theo thứ tự đề nghị)

### A. Ví điểm, nhân viên nhập hóa đơn (đã làm)
- Migration 019 (đã làm, theo quyết định ở mục 5):
  - `member_points`: một dòng mỗi hóa đơn (nhà hàng, số hóa đơn, tiền món, điểm, hạn 12 tháng, người nhập, thu hồi). Duy nhất theo (nhà hàng, số hóa đơn) khi chưa thu hồi.
  - `member_settings.vnd_per_point` (mặc định 10.000đ) và `member_tiers.point_rate` (mặc định 1,00).
  - `brands` và `restaurants.brand_id` để lại cho giai đoạn C (hộ chiếu), khi cần.
- Luật thuần trong `lib/members/points.ts`, có test: `floor(tiền món / 10.000)`, nhân hệ số của hạng khách có trước lượt này, làm tròn xuống một lần (368.000đ → 36 điểm; ×1,2 → 43).
- `/admin/check-in`: sau khi quét QR, nhập số hóa đơn iPos và tiền món. Hóa đơn thứ hai cùng ngày vẫn được điểm, lượt ghé không tính lại. Editor và Admin thu hồi trong 7 ngày, ghi lý do vào audit.
- CSV cho Finance ở `/admin/members`: mọi hóa đơn đã nhập trong khoảng ngày chọn (tối đa 93 ngày), kể cả hóa đơn đã thu hồi.
- App: thẻ hiện số điểm; trang thẻ hiện điểm sắp hết hạn trong 30 ngày và các hóa đơn đã được điểm.
- Hết hạn tính theo thời gian (12 tháng sau hóa đơn), không cần cron. Thứ tự dùng lô sắp hết hạn trước và số dư âm khi hoàn tiền thuộc giai đoạn B, khi có trừ điểm.

### B. Đổi thưởng và ví voucher
- `rewards_catalog` (100 FP đổi tráng miệng, ... 4.000 FP đổi voucher 1 triệu) do quản trị sửa, và `member_vouchers` (mã dùng một lần, hạn, điều kiện hóa đơn tối thiểu). Quà theo hạng hiện có chuyển thành voucher.
- Đổi điểm: một transaction khóa dòng thành viên, trừ điểm và tạo voucher. Lỗi thì không trừ gì.
- Quầy quét QR voucher, nhập mã hóa đơn rồi xác nhận dùng. Hai quầy không dùng được cùng một mã.
- App: màn Ví voucher.

### C. Hộ chiếu ẩm thực
- Tính từ sổ điểm của A: mỗi thương hiệu khác nhau có hóa đơn từ 300.000đ trong chu kỳ 90 ngày thì được một dấu. Không cần thêm cách nhập dữ liệu.
- Đạt mốc 2/4/6 thương hiệu thì cấp thưởng trong cùng transaction với lần tích điểm. Hoàn tiền thì mất dấu và thu hồi quà chưa dùng.
- Không mở mốc 6 khi chưa đủ 6 thương hiệu đang hoạt động.
- App: màn hộ chiếu hiện 6 logo và các dấu đã có.

### D. Thực đơn, Smart Budget, gợi ý cá nhân
- `menu_items`, gắn theo chi nhánh: tên vi/en, giá đã gồm thuế phí, khẩu phần, nhóm món, nhãn, giờ bán, trạng thái, trạng thái xác minh, ngày cập nhật giá.
- Nhập từ Excel của F&B qua script chạy thử trước khi ghi (theo mẫu content pack), có màn CMS sửa từng món. Khách chỉ thấy món đã duyệt.
- Smart Budget là hàm thuần, có test:
  - Lọc món đang bán; mỗi phương án chỉ thuộc một chi nhánh; đưa 3–5 phương án có tổng không vượt ngân sách.
  - Ca thử của đề xuất: 220.000đ với ngân sách 200.000đ thì loại phương án.
  - Không có kết quả thì báo mức ngân sách thấp nhất có dữ liệu. Nhóm trên 20 người thì chuyển sang đặt đoàn.
- Món yêu thích (`member_saved_items`) và tối đa 3 sở thích tự khai. Gợi ý theo luật, khoảng 70% món hợp khẩu vị và 30% thương hiệu chưa ghé; chưa dùng học máy.

### E. Trợ lý AI trên thực đơn
- Bật lại chat đã có, thêm công cụ tra thực đơn chỉ trả về ID món hợp lệ. App vẽ thẻ món từ ID, nên mô hình không bịa được giá.
- Làm theo skill `tinh-nang-ai`:
  - Bộ câu hỏi đánh giá có trước prompt, gồm ca từ chối, ca chèn lệnh, ca dị ứng.
  - Không gửi thông tin cá nhân cho nhà cung cấp AI.
  - Có nút "báo sai".

### F. Tự động hóa và hộp thư trong app
- Chạy trong cron hằng ngày. Bảng `member_events` có khóa duy nhất (thành viên, chiến dịch, kỳ) nên không cấp trùng, và ghi cả lý do không cấp.
- Các chiến dịch:
  - Chào mừng: cấp voucher 50.000đ khi đăng ký.
  - Sinh nhật: chỉ khi khách tự khai ngày sinh (trường tùy chọn).
  - Win-back: sau 30 ngày chưa dùng bữa, trong ngân sách chiến dịch.
  - Nhắc điểm sắp hết hạn: còn 30, 7, 1 ngày.
  - Báo lên hạng.
- Hộp thư trong app; không gửi push.

### G. Điểm danh, nhiệm vụ tuần, vòng quay
- Làm sau cùng, khi luật sư và Finance đã duyệt thể lệ.
- Giờ tính theo máy chủ (Asia/Ho_Chi_Minh). Trần 30 FP/tháng cho điểm không có giao dịch. Kết quả vòng quay quay ở máy chủ bằng số ngẫu nhiên an toàn. Mỗi lượt có khóa để gửi lại không cộng trùng.
- Màn quản trị chiến dịch đi kèm: ngân sách, tồn quà, trạng thái nháp/chạy/dừng.

### Việc nhỏ, làm lúc nào cũng được
- **Đặt đoàn:** form gồm nhà hàng, ngày giờ, số khách, ngân sách, nhu cầu; gửi email vào hộp thư Sales qua outbox.
- **Thanh 5 tab** (Home | Discover | Smart Dining | Rewards | Account): đổi khi D xong. Trước đó tab "Smart Dining" chưa có nội dung.

## 4. Cố ý chưa làm
- **Tích hợp POS:** chờ biết hệ thống và API; khi có thì thay bước nhập tay ở A.
- **Học máy:** chỉ làm khi đủ dữ liệu đáng tin.
- **Push:** đề xuất cũng nói không.
- **Smart Combo riêng:** đề xuất cũng không làm thành tính năng riêng.
- **Giới thiệu bạn bè, ngày nhân đôi điểm:** để sau F. Giới thiệu bạn bè cần chống gian lận; ngày nhân đôi điểm cần màn cấu hình chiến dịch.
- **Scratch & Win, quiz:** đề xuất đã loại.

## 5. Quyết định của chủ dự án (2026-12-18)
1. App vẫn là **Furama Dining World** (mọi nhà hàng). Nhà hàng nào tham gia chương trình điểm thì chọn ở `/admin/settings/members`, như hiện nay.
2. Hạng **giữ theo số lần ghé**. Hạng chỉ nhân điểm (hệ số 1,00–3,00, mặc định 1,00 tới khi Finance duyệt). Mục "hạng theo chi tiêu" của giai đoạn A bỏ.
3. Điểm từ hóa đơn nhập tay **dùng được ngay**; Editor và Admin thu hồi được trong 7 ngày, có lý do. Lễ tân không thu hồi được.
4. Máy tính tiền là **iPos**. Số hóa đơn là duy nhất trong từng nhà hàng. Nối thẳng iPos làm sau, khi biết iPos có cách nào cho lấy dữ liệu hóa đơn.
5. Nhiều người ở F&B gửi thực đơn, nên giai đoạn D cần một mẫu Excel chung và bước gộp có kiểm trùng.

Giai đoạn A đã làm: migration 019, ô hóa đơn ở `/admin/check-in`, thu hồi, CSV cho Finance ở `/admin/members`, điểm trên thẻ trong app.
