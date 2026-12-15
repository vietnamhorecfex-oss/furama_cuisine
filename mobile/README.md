# Furama Dining — app khách (Flutter)

Client mỏng của web: không DB, không nghiệp vụ riêng. Mọi luật đặt bàn chạy trên server như form web.

| App gọi | Route web |
|---|---|
| Nội dung (nhà hàng, điểm đến, ẩm thực, ưu đãi, tin, chữ lỗi, chính sách) | `GET /api/app/content?lang=` |
| Trang một nhà hàng | `GET /api/app/restaurant?slug=&lang=` |
| Lịch / giờ trống | `GET /api/availability` (như web) |
| Gửi đặt bàn | `POST /api/reservations` (cùng đường với `submitReservation`; honeypot + giới hạn 10 lần/10 phút mỗi IP thay BotID) |

"Của tôi" là các đặt bàn gửi từ máy này (`shared_preferences`), chỉ lưu mã, nhà hàng, ngày giờ, số khách — không lưu tên, SĐT, email.

Khi web bật chương trình thành viên (`members` trong `/api/app/content` khác `null`), tab này thành "Thẻ": `lib/member.dart` giữ thẻ và token trên máy, `lib/screens/sign_in.dart` là đăng nhập bằng mã, `lib/screens/member.dart` là thẻ, mã QR, quà và tài khoản. Tắt chương trình thì app không còn dấu vết gì của nó. Màn mã QR tự hỏi lại máy chủ mỗi 5 giây trong 2 phút để báo ngay khi nhân viên quét. Kênh Zalo/SMS tự hiện khi web có nhà cung cấp.

Giao diện theo bản V3 (sáng như web): màu và chữ lấy từ `styles/tokens.css`, khai báo ở `lib/ui.dart`.

Ngôn ngữ: vi, en, th, ko, ja, zh-hans (`lib/l10n.dart`). Chữ của app có đủ 6 ngôn ngữ; nội dung, câu báo lỗi và chính sách lấy từ web, web mới có vi và en nên 4 ngôn ngữ còn lại nhận tiếng Anh. Bản dịch th/ko/ja/zh là bản nháp, cần người bản ngữ duyệt. Font kèm app (Crimson Pro, Be Vietnam Pro, giấy phép OFL trong `assets/fonts`) chỉ có chữ Latin và tiếng Việt; chữ Thái, Hàn, Nhật, Trung dùng font Noto có sẵn của Android.

```sh
flutter test                                    # util + cả luồng đặt bàn với web giả
flutter run --dart-define=API_BASE=http://10.0.2.2:3000   # emulator → next dev trên máy
flutter build apk --release --target-platform android-arm64
```

Mặc định `API_BASE` là `https://furama-cuisine.vercel.app`; các route `/api/app/*` và `/api/reservations` phải được deploy trước.

Chưa làm: trợ lý AI (màn "đề xuất" trong mockup — web chưa có AI cho khách), "Còn bàn tối nay" trên trang chủ (cần 1 lời gọi availability mỗi nhà hàng), tra mã FC- từ máy khác (chưa có API), iOS (cần Mac), khoá ký release (APK hiện ký bằng khoá debug).
