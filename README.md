# MacTidy (tên tạm)

App macOS viết bằng SwiftUI để dọn dẹp và theo dõi máy, dùng Mole CLI để tìm file có thể dọn.

## Chức năng

- **Tổng quan**: việc nên xử lý, CPU từng nhân, GPU, bộ nhớ, ổ đĩa, pin, mạng, nhiệt độ, quạt, và app nào đang dùng nhiều; bấm ô Bộ nhớ, Pin hoặc Còn trống để xem chi tiết; có bảng nhanh trên thanh menu. Có thể bật thông báo khi ổ đĩa sắp đầy.
- **Dọn dẹp**: cache, log, thư mục build, file cài đặt, file trùng lặp, file lớn lâu không dùng, dữ liệu của app đã gỡ, phiên Claude Code và Codex cũ. Tìm, sắp xếp và xem nhanh file trước khi chọn. Có danh sách luôn bỏ qua.
- **Gỡ ứng dụng**: gỡ một hoặc nhiều app cùng dữ liệu đi kèm (app đang mở được bỏ qua), hoặc chỉ xóa dữ liệu. Lọc app 6 tháng chưa mở.
- **Tiến trình**: xem, tìm, thoát hoặc buộc thoát tiến trình của bạn.
- **Khởi động cùng máy**: bật, tắt tác vụ chạy ngầm của người dùng, bỏ mục đã hỏng, báo khi có mục mới.
- **Cập nhật**: Homebrew (từng bản hoặc tất cả), App Store và app dùng Sparkle; bỏ qua bản không cần, xem có gì mới khi nguồn cập nhật có trang giới thiệu.
- **Công cụ**: giữ máy thức, lau màn hình, ẩn icon desktop, tháo ổ ngoài, đo tốc độ mạng, xem app dùng mạng.
- **Dung lượng ổ đĩa**: bản đồ ô và danh sách, xem nhanh file bằng phím cách.
- **Bảo trì**: Quick Look, DNS, menu "Mở bằng", AirDrop, bảng nhớ tạm, menu bàn phím, Finder, Dock và vài mục khác.
- **Lịch sử**: khôi phục cả nhóm hoặc từng mục đã chuyển vào Thùng rác, kể cả khi app bị tắt giữa chừng.

App không xóa vĩnh viễn. File chỉ vào Thùng rác sau khi bạn chọn và xác nhận, nên ổ đĩa chỉ trống thêm khi bạn dọn Thùng rác.

## Giới hạn

- App do root sở hữu có thể không gỡ được; dịch vụ hệ thống chỉ xem.
- Gỡ app cài bằng Homebrew không xóa bản ghi của Homebrew.
- Không có điều khiển quạt, giới hạn sạc và độ sáng màn hình ngoài, vì macOS không có API công khai cho chúng.
- Dữ liệu của app đã gỡ được đoán theo tên nhà phát triển; hãy xem lại trước khi chọn.
- Một số cache cần quyền Full Disk Access.

## Ngôn ngữ

App theo ngôn ngữ của macOS: tiếng Việt hoặc tiếng Anh, máy dùng ngôn ngữ khác thì hiện tiếng Anh. Muốn đổi riêng cho MacTidy: System Settings > General > Language & Region > Applications. Chữ trong code là tiếng Anh, bản dịch nằm ở `Localization/Localizable.xcstrings`.

## Build

Cần macOS 14 trở lên, Xcode có Swift 6 và Mole CLI (`brew install mole`). Thiếu Mole thì chỉ phần tìm bộ nhớ đệm và thư mục build, trang xem ổ đĩa và sức khỏe pin không chạy.

    scripts/check.sh
    scripts/build-app.sh
    open dist/MacTidy.app

Mã nguồn theo GPL-3.0-or-later. Nguồn gốc: xem [NOTICE.md](NOTICE.md).
