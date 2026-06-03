create database seesion_07;

create schema tong_hop;

set search_path to tong_hop;

create table lophoc
(
    id      serial primary key,
    ma_lop  varchar(20) unique,
    ten_lop varchar(100),
    khoa_id integer
);

create table monhoc
(
    id      serial primary key,
    ma_mon  varchar(20) unique,
    ten_mon varchar(100)
);

create table sinhvien
(
    id         serial primary key,
    ma_sv      varchar(20) unique,
    ho_ten     varchar(100) not null,
    email      varchar(150) not null,
    gioi_tinh  varchar(10),
    que_quan   varchar(100),
    ngay_sinh  date,
    lop_id     integer references lophoc (id),
    created_at timestamp default now()
);


create table bangdiem
(
    id           serial primary key,
    sinh_vien_id integer references sinhvien (id),
    mon_hoc_id   integer references monhoc (id),
    diem_so      decimal(4, 2),
    hoc_ky       varchar(10),
    created_at   timestamp default now()
);

insert into lophoc (ma_lop, ten_lop, khoa_id)
values ('it01', 'kỹ thuật phần mềm 1', 1),
       ('it02', 'kỹ thuật phần mềm 2', 1),
       ('biz01', 'quản trị kinh doanh 1', 2);


insert into monhoc (ma_mon, ten_mon)
values ('java01', 'lập trình java cơ bản'),
       ('db01', 'cơ sở dữ liệu postgresql'),
       ('web01', 'phát triển web frontend');

insert into sinhvien (ma_sv, ho_ten, email, gioi_tinh, que_quan, ngay_sinh, lop_id)
values ('sv001', 'nguyễn văn nam', 'nam.nguyen@techmaster.edu.vn', 'nam', 'hà nội', '2005-01-15', 1),
       ('sv002', 'trần thị lan', 'lan.tran@techmaster.edu.vn', 'nữ', 'hải phòng', '2005-03-20', 1),
       ('sv003', 'lê hoàng bách', 'bach.le@techmaster.edu.vn', 'nam', 'hà nội', '2004-11-05', 2),
       ('sv004', 'phạm mai anh', 'anh.pham@techmaster.edu.vn', 'nữ', 'đà nẵng', '2005-08-12', 3),
       ('sv005', 'vũ hải đăng', 'dang.vu@techmaster.edu.vn', 'nam', 'hồ chí minh', '2004-12-30', 2);

insert into bangdiem (sinh_vien_id, mon_hoc_id, diem_so, hoc_ky)
values (1, 1, 8.5, 'ky1_2025'),
       (1, 2, 7.0, 'ky1_2025'),
       (2, 1, 9.0, 'ky1_2025'),
       (2, 2, 8.5, 'ky1_2025'),
       (3, 2, 6.0, 'ky1_2025'),
       (3, 3, 7.5, 'ky1_2025'),
       (4, 3, 9.5, 'ky1_2025'),
       (5, 1, 5.5, 'ky1_2025'),
       (5, 2, 6.5, 'ky1_2025');

-- phần 1: index optimization
-- 1.1. phân tích hiện trạng (quét toàn bảng)
explain analyze
select *
from sinhvien
where email = 'nam.nguyen@techmaster.edu.vn';

-- 1.2. tạo các index cần thiết để tối ưu
-- index cho email (hỗ trợ tìm kiếm chính xác, tốc độ cực nhanh)
create index idx_sinhvien_email on sinhvien (email);

-- index cho khóa ngoại (cực kỳ quan trọng để tăng tốc độ join với bảng lophoc)
create index idx_sinhvien_lop on sinhvien (lop_id);

-- index cho quê quán (tăng tốc khi lọc báo cáo theo địa phương)
create index idx_sinhvien_quequan on sinhvien (que_quan);

-- composite index cho cả giới tính và quê quán (tối ưu cho các truy vấn group by cả 2 cột)
create index idx_sinhvien_gioitinh_quequan on sinhvien (gioi_tinh, que_quan);

-- 1.3. so sánh hiệu năng sau khi tạo index
-- lúc này explain analyze sẽ trả về "index scan", thời gian thực thi giảm xuống mức ms
explain analyze
select *
from sinhvien
where email = 'nam.nguyen@techmaster.edu.vn';


-- phần 2: view design
-- 2.1. tạo view cho báo cáo điểm tổng hợp (đã bổ sung que_quan, gioi_tinh)
create view v_bao_cao_diem as
select sv.ma_sv,
       sv.ho_ten,
       sv.email,
       sv.que_quan,
       sv.gioi_tinh,
       l.ten_lop,
       count(bd.id)    as so_mon_hoc,
       avg(bd.diem_so) as diem_trung_binh
from sinhvien sv
         join lophoc l on sv.lop_id = l.id
         join bangdiem bd on sv.id = bd.sinh_vien_id
group by sv.ma_sv, sv.ho_ten, sv.email, sv.que_quan, sv.gioi_tinh, l.ten_lop;

-- 2.2. tạo view thống kê lớp học (sĩ số, điểm tb, phân loại)
create view v_thong_ke_lop as
select ten_lop,
       count(ma_sv)                                                                      as si_so,
       round(avg(diem_trung_binh), 2)                                                    as diem_tb_lop,
       sum(case when diem_trung_binh >= 8.0 then 1 else 0 end)                           as sinh_vien_gioi,
       sum(case when diem_trung_binh >= 6.5 and diem_trung_binh < 8.0 then 1 else 0 end) as sinh_vien_kha,
       sum(case when diem_trung_binh < 6.5 then 1 else 0 end)                            as sinh_vien_trung_binh
from v_bao_cao_diem
group by ten_lop;

-- 2.3. tạo materialized view (chụp lại kết quả để truy xuất tức thì)
create materialized view mv_thong_ke_toan_truong as
select que_quan,
       gioi_tinh,
       count(*)             as so_luong,
       avg(diem_trung_binh) as diem_tb_tinh
from v_bao_cao_diem
group by que_quan, gioi_tinh;


-- phần 4: security with view
-- 4.1. tạo view bảo mật cho sinh viên (dựa vào hàm current_user của database)
create view v_sinh_vien_ca_nhan as
select ma_sv,
       ho_ten,
       email,
       ten_lop,
       diem_trung_binh
from v_bao_cao_diem
where email = current_user;

-- 4.2. tạo view cho giảng viên (ẩn các thông tin như email, quê quán)
create view v_giang_vien as
select ma_sv,
       ho_ten,
       ten_lop,
       diem_trung_binh
from v_bao_cao_diem;