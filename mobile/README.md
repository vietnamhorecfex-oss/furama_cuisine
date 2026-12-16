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
# phát hành: một file cho mỗi loại chip (máy hiện nay: arm64-v8a); `flutter clean` trước, nếu không có thể thiếu symbols
flutter build apk --release --split-per-abi --target-platform android-arm,android-arm64 --obfuscate --split-debug-info=symbols/<phiên bản>
# một file cho mọi điện thoại, nặng gần gấp đôi: bỏ --split-per-abi, thêm --build-number=<2000 + số build>
```

Giữ lại `symbols/<phiên bản>` của mỗi bản đã phát (không nằm trong git): thiếu nó thì báo lỗi từ máy khách không đọc được (`flutter symbolize`). Bản theo chip có version code 1000/2000 + số build, nên bản một file cần `--build-number` như trên mới cài đè được.

Khoá ký release: `android/key.properties` (không nằm trong git) chỉ tới file khoá; trên máy build hiện tại, cả hai ở `C:\tools\keystores\furama-dining`. Mất khoá hoặc mật khẩu là không cập nhật được app đã cài, nên phải có bản sao ở nơi khác. Thiếu `key.properties` thì APK release không được ký và không cài được. Các bản tới 0.6.1 ký bằng khoá debug: phải gỡ ra rồi mới cài được 0.6.2 trở đi.

Giữ app nhẹ: ảnh kèm app là WebP; font đã cắt còn chữ Latin, tiếng Việt và ký hiệu (`fontTools.subset`), thay font thì cắt lại; thư viện native được nén trong `android/app/build.gradle.kts`, lên Google Play thì bỏ.

Mặc định `API_BASE` là `https://furama-cuisine.vercel.app`; các route `/api/app/*` và `/api/reservations` phải được deploy trước.

Chưa làm: trợ lý AI (màn "đề xuất" trong mockup — web chưa có AI cho khách), "Còn bàn tối nay" trên trang chủ (cần 1 lời gọi availability mỗi nhà hàng), tra mã FC- từ máy khác (chưa có API), iOS (cần Mac).
