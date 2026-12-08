# TinClean

Ứng dụng macOS để dọn cache và nhật ký, xem tệp liên quan khi gỡ ứng dụng, và duyệt dữ liệu trên ổ đĩa. Giao diện bằng tiếng Anh.

## Tải và cài đặt

Yêu cầu Mac dùng Apple Silicon (M1 trở lên) và macOS 13 hoặc mới hơn.

1. Tải [TinClean 1.4.2 (.dmg)](TinClean-1.4.2-Apple-Silicon.dmg?raw=true).
2. Mở tệp DMG, rồi kéo **TinClean** vào **Applications**. Chọn **Replace** nếu đã cài bản cũ.
3. Mở TinClean từ **Applications**.

Bộ cài được ký ad hoc và chưa được Apple công chứng. macOS có thể hiện cảnh báo khi mở lần đầu.

## Sử dụng TinClean

| Mục | Cách dùng |
| --- | --- |
| **Cleanup** | Bấm **Scan** để xem cache và nhật ký của tài khoản hiện tại. Dòng **Scan Scope** cho biết phạm vi quét. |
| **Uninstall Apps** | Chọn một ứng dụng để xem các tệp liên quan. **Scan Scope** hiển thị tên ứng dụng đang được quét. Kiểm tra tệp dữ liệu và tệp tùy chọn trước khi chọn. |
| **Disk Browser** | Chọn vị trí trong **Locations**. Dùng **Browse** để mở thư mục trong TinClean hoặc **Finder** để xem vị trí trong Finder. Chọn một thư mục rồi bấm **Calculate Size** để tính dung lượng. |
| **Dark Mode / Light Mode** | Bấm nút ở góc trên bên phải để đổi giao diện. TinClean ghi nhớ lựa chọn. |

Tick các ô trong cột **Select**, bấm **Move to Trash**, rồi xác nhận. TinClean hiển thị kết quả sau khi xử lý. Bạn có thể khôi phục các mục từ Thùng rác trước khi dọn trống.

Khi ứng dụng cần quyền quản trị để gỡ, bấm **Show App in Finder** trong thông báo lỗi. Chuyển ứng dụng vào Thùng rác từ Finder và xác thực nếu macOS yêu cầu. Sau đó quay lại TinClean, bấm **Scan Again** để kiểm tra tệp còn lại.

## Gỡ TinClean

Mở **Uninstall Apps**, chọn **TinClean (this app)**, tick ứng dụng và bấm **Move to Trash**. Sau khi xem kết quả, chọn **Quit TinClean**.

## Biên dịch từ mã nguồn

Cài Xcode Command Line Tools, rồi chạy từ thư mục repository:

```sh
zsh build.sh
```

Ứng dụng và bộ cài được tạo trong thư mục `build/`.
