
CREATE DATABASE MY;

CREATE SCHEMA IF NOT EXISTS myiudat;

-- Yêu cầu 1: Tạo bảng products (Sản phẩm)
CREATE TABLE products (
                          product_id SERIAL PRIMARY KEY,
                          name VARCHAR(50),
                          stock INT
);

-- Yêu cầu 2: Tạo bảng sales (Đơn bán hàng)
CREATE TABLE sales (
                       sale_id SERIAL PRIMARY KEY,
                       product_id INT REFERENCES products(product_id),
                       quantity INT
);

-- Bơm một ít dữ liệu mẫu để lát nữa test
INSERT INTO products (name, stock) VALUES
                                       ('Bàn phím cơ', 10),
                                       ('Chuột Gaming', 5);

-- Yêu cầu 3.1: Viết Hàm kiểm tra tồn kho
CREATE OR REPLACE FUNCTION check_stock_before_sale()
    RETURNS TRIGGER AS $$
DECLARE
    ton_kho_hien_tai INT;
BEGIN
    -- Lấy số lượng tồn kho hiện tại của sản phẩm đang được mua nhét vào biến ton_kho_hien_tai
    SELECT stock INTO ton_kho_hien_tai
    FROM products
    WHERE product_id = NEW.product_id;

    -- Kiểm tra: Nếu số lượng mua lớn hơn tồn kho thì báo lỗi ngay lập tức
    IF NEW.quantity > ton_kho_hien_tai THEN
        RAISE EXCEPTION '🚨 Lỗi: Không đủ hàng! Kho chỉ còn %, nhưng bạn muốn mua %', ton_kho_hien_tai, NEW.quantity;
    END IF;

    -- Nếu qua được bước kiểm tra trên (đủ hàng), cho phép thao tác INSERT được đi tiếp
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Yêu cầu 3.2: Khai báo TRIGGER BEFORE INSERT gắn vào bảng sales
CREATE TRIGGER trg_check_stock
    BEFORE INSERT ON sales
    FOR EACH ROW
EXECUTE FUNCTION check_stock_before_sale();

-- Lệnh này sẽ chạy thành công, dữ liệu được ghi vào bảng sales bình thường.
INSERT INTO sales (product_id, quantity) VALUES (1, 3);

-- Thử mua 20 con chuột Gaming (product_id = 2) trong khi kho chỉ có 5
INSERT INTO sales (product_id, quantity) VALUES (2, 20);

-- Yêu cầu 1: Viết Hàm thực thi (Trigger Function)
CREATE OR REPLACE FUNCTION update_stock_after_sale()
    RETURNS TRIGGER AS $$
BEGIN
    -- Tự động trừ số lượng tồn kho của sản phẩm tương ứng với số lượng vừa bán
    UPDATE products
    SET stock = stock - NEW.quantity
    WHERE product_id = NEW.product_id;

    RETURN NEW; -- Bắt buộc đối với trigger cấp độ dòng
END;
$$ LANGUAGE plpgsql;

-- Yêu cầu 2: Khai báo TRIGGER AFTER INSERT gắn vào bảng sales
CREATE TRIGGER trg_decrease_stock_after_sale
    AFTER INSERT ON sales
    FOR EACH ROW
EXECUTE FUNCTION update_stock_after_sale();
-- Dùng lại bảng products từ bài tập trước, hãy xem sản phẩm 1 còn bao nhiêu tồn kho
SELECT * FROM products WHERE product_id = 1;

-- Khách hàng mua thêm 2 chiếc "Bàn phím cơ" (product_id = 1)
INSERT INTO sales (product_id, quantity) VALUES (1, 2);

-- Xem lại kho hàng xem có tự động trừ từ 7 xuống 5 không nhé
SELECT * FROM products WHERE product_id = 1;
-- Thêm cột price vào bảng products (nếu chưa có) và cập nhật giá mẫu
ALTER TABLE products ADD COLUMN IF NOT EXISTS price NUMERIC(10,2);
UPDATE products SET price = 1500.00 WHERE product_id = 1; -- Bàn phím cơ
UPDATE products SET price = 25.00 WHERE product_id = 2;   -- Chuột Gaming

-- Yêu cầu 1: Tạo bảng orders theo đúng thiết kế
CREATE TABLE orders (
                        order_id SERIAL PRIMARY KEY,
                        product_id INT REFERENCES products(product_id),
                        quantity INT,
                        total_amount NUMERIC
);

-- Yêu cầu 2.1: Viết Hàm tính toán (Trigger Function)
CREATE OR REPLACE FUNCTION calculate_total_amount()
    RETURNS TRIGGER AS $$
DECLARE
    gia_san_pham NUMERIC;
BEGIN
    -- Tra cứu giá bán của sản phẩm đang được mua và lưu vào biến gia_san_pham
    SELECT price INTO gia_san_pham
    FROM products
    WHERE product_id = NEW.product_id;

    -- Tự động tính tổng tiền: gán giá trị mới cho cột total_amount trước khi lưu
    NEW.total_amount := NEW.quantity * gia_san_pham;

    -- Trả về dòng dữ liệu (NEW) đã được "độ" thêm cột total_amount
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Yêu cầu 2.2: Gắn TRIGGER BEFORE INSERT vào bảng orders
CREATE TRIGGER trg_auto_calc_total
    BEFORE INSERT ON orders
    FOR EACH ROW
EXECUTE FUNCTION calculate_total_amount();

-- Yêu cầu 3.1: Thêm vài đơn hàng (Cố tình không truyền giá trị cho total_amount)
INSERT INTO orders (product_id, quantity) VALUES (1, 2); -- Mua 2 Bàn phím cơ (giá 1500.00)
INSERT INTO orders (product_id, quantity) VALUES (2, 5); -- Mua 5 Chuột (giá 25.00)

-- Yêu cầu 3.2: Kiểm tra kết quả
SELECT * FROM orders;