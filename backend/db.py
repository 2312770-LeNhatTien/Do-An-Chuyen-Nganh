"""
Co so du lieu SQLite.

Chon SQLite thay vi PostgreSQL vi:
  - Khong can cai dat va chay mot may chu rieng
  - Toan bo du lieu nam trong mot tep, de sao luu va nop kem do an
  - Quy mo mot trang trai, vai nguoi dung, vai nghin ban ghi - thua suc

CAC BANG
  nguoi_dung       tai khoan (dang nhap Google hoac mat khau),
                   vai tro quan_ly / nguoi_dung
  phien_dang_nhap  ma dang nhap (token) cua tung lan dang nhap
  loai_rau         loai cay va khoang mat do hop ly (nguong canh bao),
                   dung chung, quan ly chinh
  vuon             vuon cua tung nguoi (moi nguoi la chu vuon cua minh)
  khu_vuc          khu vuc trong mot vuon
  lan_do           moi lan do (anh, video, dem truc tiep)
  canh_bao         sinh tu dong khi lan do co mat do ngoai nguong
"""
import json
import sqlite3
import unicodedata
from contextlib import contextmanager
from datetime import datetime, timedelta

import config
from mat_do import goi_y

DUONG_DAN_DB = config.DUONG_DAN_DB


SO_DO = """
CREATE TABLE IF NOT EXISTS nguoi_dung (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    ten_dang_nhap   TEXT    NOT NULL UNIQUE,       -- tai khoan Google: email
    mat_khau        TEXT    NOT NULL,              -- da bam; '' = chi dang nhap Google
    ho_ten          TEXT    NOT NULL,
    vai_tro         TEXT    NOT NULL DEFAULT 'nguoi_dung',  -- 'quan_ly' | 'nguoi_dung'
    dang_hoat_dong  INTEGER NOT NULL DEFAULT 1,    -- 0 = da khoa
    ngay_tao        TEXT    NOT NULL,
    email           TEXT,
    google_sub      TEXT,                          -- ma tai khoan Google
    anh             TEXT                           -- anh dai dien Google
);

CREATE TABLE IF NOT EXISTS phien_dang_nhap (
    token           TEXT    PRIMARY KEY,
    nguoi_dung_id   INTEGER NOT NULL,
    het_han         TEXT    NOT NULL,
    FOREIGN KEY (nguoi_dung_id) REFERENCES nguoi_dung(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS loai_rau (
    ma              TEXT    PRIMARY KEY,           -- vd 'xa_lach', tu sinh tu ten
    ten             TEXT    NOT NULL UNIQUE,
    mat_do_min      REAL    NOT NULL,              -- cay/m2
    mat_do_max      REAL    NOT NULL,
    ghi_chu         TEXT
);

CREATE TABLE IF NOT EXISTS vuon (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    chu_id          INTEGER NOT NULL REFERENCES nguoi_dung(id) ON DELETE CASCADE,
    ten             TEXT    NOT NULL,
    dia_chi         TEXT,
    ghi_chu         TEXT,
    ngay_tao        TEXT    NOT NULL,
    UNIQUE (chu_id, ten)
);

CREATE TABLE IF NOT EXISTS khu_vuc (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    ten             TEXT    NOT NULL,
    loai_rau        TEXT    NOT NULL,
    dien_tich       REAL,                          -- m2, dien tich ca khu vuc
    ngay_trong      TEXT,                          -- YYYY-MM-DD
    ghi_chu         TEXT,
    ngay_tao        TEXT    NOT NULL,
    vuon_id         INTEGER REFERENCES vuon(id) ON DELETE CASCADE,
    chu_id          INTEGER REFERENCES nguoi_dung(id) ON DELETE CASCADE,
    FOREIGN KEY (loai_rau) REFERENCES loai_rau(ma),
    UNIQUE (vuon_id, ten)
);

CREATE TABLE IF NOT EXISTS lan_do (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    ma_phien        TEXT    NOT NULL,
    thoi_diem       TEXT    NOT NULL,
    khu_vuc_id      INTEGER REFERENCES khu_vuc(id) ON DELETE CASCADE,
    nguoi_do_id     INTEGER REFERENCES nguoi_dung(id) ON DELETE SET NULL,
    loai_rau        TEXT    NOT NULL,
    nguon           TEXT    NOT NULL,              -- 'anh' | 'video' | 'truc_tiep'
    so_cay          INTEGER NOT NULL,
    dien_tich       REAL,                          -- m2 vung chup (uoc tinh)
    mat_do          REAL,                          -- cay/m2
    do_che_phu      REAL,                          -- % mat dat duoc la phu
    trang_thai      TEXT    NOT NULL,              -- 'thua' | 'dat' | 'day' | 'chua_ro'
    thong_bao       TEXT,
    ghi_chu         TEXT,
    anh_ket_qua     TEXT,                          -- duong dan tuong doi
    anh_ban_do      TEXT,
    video           TEXT,
    khung_tieu_bieu TEXT,                          -- JSON: danh sach duong dan
    chi_tiet        TEXT,                          -- JSON: thong tin them
    chu_id          INTEGER REFERENCES nguoi_dung(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS canh_bao (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
    lan_do_id    INTEGER NOT NULL,
    loai         TEXT    NOT NULL,              -- 'day' hoac 'thua'
    noi_dung     TEXT    NOT NULL,
    da_xem       INTEGER NOT NULL DEFAULT 0,
    thoi_diem    TEXT    NOT NULL,
    FOREIGN KEY (lan_do_id) REFERENCES lan_do(id) ON DELETE CASCADE
);
"""

# Cot moi cua bang lan_do, them vao co so du lieu cu (ban truoc chi co
# ten_luong dang chu). Thu tu: ten cot, kieu.
COT_MOI_LAN_DO = [
    ("khu_vuc_id", "INTEGER REFERENCES khu_vuc(id) ON DELETE CASCADE"),
    ("nguoi_do_id", "INTEGER REFERENCES nguoi_dung(id) ON DELETE SET NULL"),
    ("do_che_phu", "REAL"),
    ("anh_ket_qua", "TEXT"),
    ("anh_ban_do", "TEXT"),
    ("video", "TEXT"),
    ("khung_tieu_bieu", "TEXT"),
    ("chi_tiet", "TEXT"),
    ("chu_id", "INTEGER REFERENCES nguoi_dung(id) ON DELETE CASCADE"),
]
COT_MOI_NGUOI_DUNG = [("email", "TEXT"), ("google_sub", "TEXT"), ("anh", "TEXT")]


def bay_gio():
    return datetime.now().isoformat(timespec="seconds")


@contextmanager
def ket_noi():
    conn = sqlite3.connect(DUONG_DAN_DB)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


def tao_ma(ten: str) -> str:
    """'Cải thảo' -> 'cai_thao'. Dung lam ma loai cay."""
    s = ten.strip().lower().replace("đ", "d")
    s = unicodedata.normalize("NFD", s)
    s = "".join(c for c in s if unicodedata.category(c) != "Mn")
    s = "".join(c if c.isalnum() else "_" for c in s)
    while "__" in s:
        s = s.replace("__", "_")
    return s.strip("_") or "loai_rau"


# ---------------------------------------------------------------------------
# KHOI TAO VA CHUYEN DU LIEU CU
# ---------------------------------------------------------------------------

def khoi_tao(bam_mat_khau):
    """
    Tao bang neu chua co, chuyen du lieu tu ban cu, tao du lieu ban dau.
    bam_mat_khau: ham bam mat khau (truyen vao de khong phu thuoc vong).
    Tra ve True neu vua tao tai khoan quan ly mac dinh.
    """
    _doi_bang_khu_vuc_cu()
    vua_tao = False
    with ket_noi() as c:
        c.executescript(SO_DO)

        # --- loai cay ban dau ---
        if c.execute("SELECT COUNT(*) FROM loai_rau").fetchone()[0] == 0:
            for ma, v in config.LOAI_RAU_BAN_DAU.items():
                c.execute("INSERT INTO loai_rau (ma, ten, mat_do_min, mat_do_max)"
                          " VALUES (?,?,?,?)", (ma, v["ten"], v["min"], v["max"]))

        # --- co so du lieu ban cu: them cot, chuyen ten luong -> khu vuc ---
        _them_cot(c, "nguoi_dung", COT_MOI_NGUOI_DUNG)
        cot = {r["name"] for r in c.execute("PRAGMA table_info(lan_do)")}
        cot_them = _them_cot(c, "lan_do", COT_MOI_LAN_DO)
        if "ten_luong" in cot and "khu_vuc_id" in cot_them:
            _chuyen_luong_sang_khu_vuc(c)
        c.execute("UPDATE nguoi_dung SET vai_tro = 'nguoi_dung' "
                  "WHERE vai_tro = 'nhan_vien'")

        c.execute("CREATE INDEX IF NOT EXISTS idx_lan_do_kv "
                  "ON lan_do(khu_vuc_id, thoi_diem)")
        c.execute("CREATE INDEX IF NOT EXISTS idx_lan_do_chu "
                  "ON lan_do(chu_id, thoi_diem)")
        c.execute("CREATE UNIQUE INDEX IF NOT EXISTS idx_google "
                  "ON nguoi_dung(google_sub) WHERE google_sub IS NOT NULL")

        # --- tai khoan quan ly mac dinh ---
        if c.execute("SELECT COUNT(*) FROM nguoi_dung").fetchone()[0] == 0:
            tk = config.TAI_KHOAN_BAN_DAU
            c.execute("""INSERT INTO nguoi_dung
                         (ten_dang_nhap, mat_khau, ho_ten, vai_tro, ngay_tao)
                         VALUES (?,?,?,?,?)""",
                      (tk["ten_dang_nhap"], bam_mat_khau(tk["mat_khau"]),
                       tk["ho_ten"], "quan_ly", bay_gio()))
            vua_tao = True

        _gan_chu_cho_du_lieu_cu(c)
    return vua_tao


def _them_cot(c, bang, ds_cot):
    """Them cot con thieu vao bang cu, tra ve ten cac cot vua them."""
    co = {r["name"] for r in c.execute(f"PRAGMA table_info({bang})")}
    them = [(t, k) for t, k in ds_cot if t not in co]
    for ten, kieu in them:
        c.execute(f"ALTER TABLE {bang} ADD COLUMN {ten} {kieu}")
    return [t for t, _ in them]


def _doi_bang_khu_vuc_cu():
    """
    Ban cu: ten khu vuc la duy nhat tren toan he thong va chua co vuon.
    Nay moi nguoi co vuon rieng, hai nguoi deu dat "Khu A" duoc, nen dung
    lai bang khu_vuc (SQLite khong bo duoc rang buoc UNIQUE bang ALTER).
    """
    if not DUONG_DAN_DB.exists():
        return
    conn = sqlite3.connect(DUONG_DAN_DB, isolation_level=None)
    try:
        cot = [r[1] for r in conn.execute("PRAGMA table_info(khu_vuc)")]
        if not cot or "vuon_id" in cot:
            return
        conn.execute("PRAGMA foreign_keys = OFF")
        conn.executescript(
            SO_DO[SO_DO.index("CREATE TABLE IF NOT EXISTS vuon"):
                  SO_DO.index("CREATE TABLE IF NOT EXISTS khu_vuc")])
        conn.execute("BEGIN")
        conn.execute("""CREATE TABLE khu_vuc_moi (
            id INTEGER PRIMARY KEY AUTOINCREMENT, ten TEXT NOT NULL,
            loai_rau TEXT NOT NULL, dien_tich REAL, ngay_trong TEXT,
            ghi_chu TEXT, ngay_tao TEXT NOT NULL,
            vuon_id INTEGER REFERENCES vuon(id) ON DELETE CASCADE,
            chu_id INTEGER REFERENCES nguoi_dung(id) ON DELETE CASCADE,
            FOREIGN KEY (loai_rau) REFERENCES loai_rau(ma),
            UNIQUE (vuon_id, ten))""")
        conn.execute("""INSERT INTO khu_vuc_moi (id, ten, loai_rau, dien_tich,
                        ngay_trong, ghi_chu, ngay_tao)
                        SELECT id, ten, loai_rau, dien_tich, ngay_trong,
                               ghi_chu, ngay_tao FROM khu_vuc""")
        conn.execute("DROP TABLE khu_vuc")
        conn.execute("ALTER TABLE khu_vuc_moi RENAME TO khu_vuc")
        conn.execute("COMMIT")
    finally:
        conn.close()


def _gan_chu_cho_du_lieu_cu(c):
    """Khu vuc, lan do cu chua co chu: gan cho quan ly dau tien, gom vao
    mot vuon 'Vuon cua toi'."""
    if not c.execute("SELECT 1 FROM khu_vuc WHERE vuon_id IS NULL LIMIT 1"
                     ).fetchone() and not c.execute(
            "SELECT 1 FROM lan_do WHERE chu_id IS NULL LIMIT 1").fetchone():
        return
    ql = c.execute("SELECT id FROM nguoi_dung WHERE vai_tro = 'quan_ly' "
                   "ORDER BY id LIMIT 1").fetchone()
    if ql is None:
        return
    chu = ql["id"]
    if c.execute("SELECT 1 FROM khu_vuc WHERE vuon_id IS NULL LIMIT 1").fetchone():
        vuon = _vuon_dau_tien(c, chu)
        c.execute("UPDATE khu_vuc SET vuon_id = ?, chu_id = ? "
                  "WHERE vuon_id IS NULL", (vuon, chu))
    c.execute("""UPDATE lan_do SET chu_id = COALESCE(
                    (SELECT chu_id FROM khu_vuc WHERE id = lan_do.khu_vuc_id),
                    nguoi_do_id, ?) WHERE chu_id IS NULL""", (chu,))


def _vuon_dau_tien(c, chu_id):
    r = c.execute("SELECT id FROM vuon WHERE chu_id = ? ORDER BY id LIMIT 1",
                  (chu_id,)).fetchone()
    if r:
        return r["id"]
    return c.execute("INSERT INTO vuon (chu_id, ten, ngay_tao) VALUES (?,?,?)",
                     (chu_id, "Vườn của tôi", bay_gio())).lastrowid


def _chuyen_luong_sang_khu_vuc(c):
    """Moi ten luong cu thanh mot khu vuc. Lan do 'Chua dat ten' de trong."""
    ma_rau = [r["ma"] for r in c.execute("SELECT ma FROM loai_rau")]
    ds = c.execute("""SELECT ten_luong, MIN(loai_rau) AS loai_rau,
                             MIN(thoi_diem) AS dau_tien
                      FROM lan_do GROUP BY ten_luong""").fetchall()
    for r in ds:
        ten = (r["ten_luong"] or "").strip()
        if not ten or ten == "Chưa đặt tên":
            continue
        loai = r["loai_rau"] if r["loai_rau"] in ma_rau else ma_rau[0]
        cur = c.execute("""INSERT INTO khu_vuc (ten, loai_rau, ngay_tao)
                           VALUES (?,?,?)""", (ten, loai, r["dau_tien"]))
        c.execute("UPDATE lan_do SET khu_vuc_id = ? WHERE ten_luong = ?",
                  (cur.lastrowid, r["ten_luong"]))
    # nguon cu chi co 'anh' / 'video' - giu nguyen


# ---------------------------------------------------------------------------
# NGUOI DUNG VA PHIEN DANG NHAP
# ---------------------------------------------------------------------------

COT_NGUOI_DUNG = ("id, ten_dang_nhap, ho_ten, vai_tro, dang_hoat_dong, ngay_tao, "
                  "email, anh, (mat_khau != '') AS co_mat_khau")


def tim_nguoi_dung_theo_ten(ten_dang_nhap: str):
    with ket_noi() as c:
        r = c.execute("SELECT * FROM nguoi_dung WHERE ten_dang_nhap = ?",
                      (ten_dang_nhap.strip(),)).fetchone()
        return dict(r) if r else None


def tim_nguoi_dung_google(google_sub: str, email: str):
    """Tim theo ma Google truoc, roi theo email (tai khoan cu cung email)."""
    with ket_noi() as c:
        r = c.execute("SELECT * FROM nguoi_dung WHERE google_sub = ?",
                      (google_sub,)).fetchone()
        if r is None and email:
            r = c.execute("""SELECT * FROM nguoi_dung WHERE google_sub IS NULL
                             AND (lower(email) = lower(?)
                                  OR lower(ten_dang_nhap) = lower(?))""",
                          (email, email)).fetchone()
        return dict(r) if r else None


def them_nguoi_dung_google(google_sub, email, ho_ten, anh):
    """Tai khoan Google moi: vai tro nguoi dung, kem mot vuon trong."""
    with ket_noi() as c:
        cur = c.execute("""INSERT INTO nguoi_dung
                           (ten_dang_nhap, mat_khau, ho_ten, vai_tro, ngay_tao,
                            email, google_sub, anh)
                           VALUES (?,?,?,?,?,?,?,?)""",
                        (email, "", ho_ten, "nguoi_dung", bay_gio(), email,
                         google_sub, anh))
        _vuon_dau_tien(c, cur.lastrowid)
        return cur.lastrowid


def cap_nhat_google(nguoi_dung_id, google_sub, email, anh):
    with ket_noi() as c:
        c.execute("UPDATE nguoi_dung SET google_sub = ?, email = ?, anh = ? "
                  "WHERE id = ?", (google_sub, email, anh, nguoi_dung_id))


def lay_nguoi_dung(nguoi_dung_id: int, kem_mat_khau=False):
    cot = "*" if kem_mat_khau else COT_NGUOI_DUNG
    with ket_noi() as c:
        r = c.execute(f"SELECT {cot} FROM nguoi_dung WHERE id = ?",
                      (nguoi_dung_id,)).fetchone()
        return dict(r) if r else None


def danh_sach_nguoi_dung():
    with ket_noi() as c:
        r = c.execute(f"""
            SELECT {COT_NGUOI_DUNG},
                   (SELECT COUNT(*) FROM lan_do WHERE nguoi_do_id = nguoi_dung.id)
                       AS so_lan_do,
                   (SELECT COUNT(*) FROM vuon WHERE chu_id = nguoi_dung.id)
                       AS so_vuon
            FROM nguoi_dung
            ORDER BY vai_tro = 'quan_ly' DESC, ho_ten""")
        return [dict(x) for x in r.fetchall()]


def them_nguoi_dung(ten_dang_nhap, mat_khau_bam, ho_ten, vai_tro):
    with ket_noi() as c:
        cur = c.execute("""INSERT INTO nguoi_dung
                           (ten_dang_nhap, mat_khau, ho_ten, vai_tro, ngay_tao)
                           VALUES (?,?,?,?,?)""",
                        (ten_dang_nhap.strip(), mat_khau_bam, ho_ten.strip(),
                         vai_tro, bay_gio()))
        return cur.lastrowid


def sua_nguoi_dung(nguoi_dung_id, **truong):
    """Chi sua cac truong duoc truyen vao (khac None)."""
    cho_phep = ("ho_ten", "vai_tro", "dang_hoat_dong", "mat_khau")
    sua = {k: v for k, v in truong.items() if k in cho_phep and v is not None}
    if not sua:
        return
    with ket_noi() as c:
        c.execute(f"UPDATE nguoi_dung SET {', '.join(k + ' = ?' for k in sua)} "
                  "WHERE id = ?", (*sua.values(), nguoi_dung_id))
        # khoa tai khoan hoac doi mat khau thi dang xuat moi thiet bi
        if "mat_khau" in sua or sua.get("dang_hoat_dong") == 0:
            c.execute("DELETE FROM phien_dang_nhap WHERE nguoi_dung_id = ?",
                      (nguoi_dung_id,))


def xoa_nguoi_dung(nguoi_dung_id):
    with ket_noi() as c:
        c.execute("DELETE FROM nguoi_dung WHERE id = ?", (nguoi_dung_id,))


def dem_quan_ly_con_hoat_dong(tru_id=None):
    with ket_noi() as c:
        return c.execute("""SELECT COUNT(*) FROM nguoi_dung
                            WHERE vai_tro = 'quan_ly' AND dang_hoat_dong = 1
                              AND id != ?""", (tru_id or -1,)).fetchone()[0]


def tao_phien(token, nguoi_dung_id, het_han):
    with ket_noi() as c:
        c.execute("DELETE FROM phien_dang_nhap WHERE het_han < ?", (bay_gio(),))
        c.execute("INSERT INTO phien_dang_nhap VALUES (?,?,?)",
                  (token, nguoi_dung_id, het_han))


def nguoi_dung_theo_token(token):
    """Tra ve nguoi dung neu token con han va tai khoan chua bi khoa."""
    with ket_noi() as c:
        r = c.execute("""
            SELECT nd.id, nd.ten_dang_nhap, nd.ho_ten, nd.vai_tro,
                   nd.dang_hoat_dong, nd.ngay_tao, nd.email, nd.anh,
                   (nd.mat_khau != '') AS co_mat_khau
            FROM phien_dang_nhap p JOIN nguoi_dung nd ON nd.id = p.nguoi_dung_id
            WHERE p.token = ? AND p.het_han > ? AND nd.dang_hoat_dong = 1""",
                      (token, bay_gio())).fetchone()
        return dict(r) if r else None


def xoa_phien(token):
    with ket_noi() as c:
        c.execute("DELETE FROM phien_dang_nhap WHERE token = ?", (token,))


# ---------------------------------------------------------------------------
# LOAI RAU
# ---------------------------------------------------------------------------

def danh_sach_loai_rau():
    with ket_noi() as c:
        r = c.execute("""
            SELECT lr.*,
                   (SELECT COUNT(*) FROM khu_vuc WHERE loai_rau = lr.ma) AS so_khu_vuc
            FROM loai_rau lr ORDER BY ten""")
        return [dict(x) for x in r.fetchall()]


def lay_loai_rau(ma):
    with ket_noi() as c:
        r = c.execute("SELECT * FROM loai_rau WHERE ma = ?", (ma,)).fetchone()
        return dict(r) if r else None


def loai_rau_mac_dinh():
    with ket_noi() as c:
        r = c.execute("SELECT * FROM loai_rau ORDER BY rowid LIMIT 1").fetchone()
        return dict(r) if r else None


def them_loai_cay_cua_mo_hinh(ds_lop):
    """Mo hinh co lop moi (vd sup_lo) ma danh muc chua co thi them tu config."""
    da_them = []
    with ket_noi() as c:
        for ma in ds_lop:
            v = config.LOAI_RAU_BAN_DAU.get(ma)
            if not v or c.execute("SELECT 1 FROM loai_rau WHERE ma = ?", (ma,)).fetchone():
                continue
            c.execute("INSERT OR IGNORE INTO loai_rau (ma, ten, mat_do_min, mat_do_max)"
                      " VALUES (?,?,?,?)", (ma, v["ten"], v["min"], v["max"]))
            da_them.append(v["ten"])
    return da_them


def them_loai_rau(ten, mat_do_min, mat_do_max, ghi_chu=""):
    ma = tao_ma(ten)
    with ket_noi() as c:
        goc, i = ma, 2
        while c.execute("SELECT 1 FROM loai_rau WHERE ma = ?", (ma,)).fetchone():
            ma, i = f"{goc}_{i}", i + 1
        c.execute("INSERT INTO loai_rau VALUES (?,?,?,?,?)",
                  (ma, ten.strip(), mat_do_min, mat_do_max, ghi_chu))
    return ma


def sua_loai_rau(ma, ten, mat_do_min, mat_do_max, ghi_chu=""):
    with ket_noi() as c:
        c.execute("""UPDATE loai_rau SET ten = ?, mat_do_min = ?, mat_do_max = ?,
                     ghi_chu = ? WHERE ma = ?""",
                  (ten.strip(), mat_do_min, mat_do_max, ghi_chu, ma))


def xoa_loai_rau(ma):
    with ket_noi() as c:
        c.execute("DELETE FROM loai_rau WHERE ma = ?", (ma,))


# ---------------------------------------------------------------------------
# VUON
# ---------------------------------------------------------------------------

def danh_sach_vuon(chu_id):
    with ket_noi() as c:
        r = c.execute("""
            SELECT v.*,
                   (SELECT COUNT(*) FROM khu_vuc WHERE vuon_id = v.id) AS so_khu_vuc
            FROM vuon v WHERE v.chu_id = ? ORDER BY v.ten""", (chu_id,))
        return [dict(x) for x in r.fetchall()]


def lay_vuon(vuon_id, chu_id):
    with ket_noi() as c:
        r = c.execute("SELECT * FROM vuon WHERE id = ? AND chu_id = ?",
                      (vuon_id, chu_id)).fetchone()
        return dict(r) if r else None


def them_vuon(chu_id, ten, dia_chi="", ghi_chu=""):
    with ket_noi() as c:
        return c.execute("""INSERT INTO vuon (chu_id, ten, dia_chi, ghi_chu, ngay_tao)
                            VALUES (?,?,?,?,?)""",
                         (chu_id, ten.strip(), dia_chi, ghi_chu, bay_gio())).lastrowid


def sua_vuon(vuon_id, ten, dia_chi="", ghi_chu=""):
    with ket_noi() as c:
        c.execute("UPDATE vuon SET ten = ?, dia_chi = ?, ghi_chu = ? WHERE id = ?",
                  (ten.strip(), dia_chi, ghi_chu, vuon_id))


def xoa_vuon(vuon_id):
    """Xoa vuon cung moi khu vuc, lan do ben trong. Tra ve tep can xoa."""
    with ket_noi() as c:
        tep = _tep_cua_lan_do(
            c, "khu_vuc_id IN (SELECT id FROM khu_vuc WHERE vuon_id = ?)",
            (vuon_id,))
        c.execute("DELETE FROM vuon WHERE id = ?", (vuon_id,))
    return tep


# ---------------------------------------------------------------------------
# KHU VUC
# ---------------------------------------------------------------------------

SQL_KHU_VUC = """
    SELECT kv.*, lr.ten AS ten_loai_rau, lr.mat_do_min, lr.mat_do_max,
           v.ten AS ten_vuon,
           (SELECT COUNT(*) FROM lan_do WHERE khu_vuc_id = kv.id) AS so_lan_do,
           g.thoi_diem  AS lan_do_cuoi,
           g.so_cay     AS so_cay_gan_nhat,
           g.mat_do     AS mat_do_gan_nhat,
           g.do_che_phu AS che_phu_gan_nhat,
           g.trang_thai AS trang_thai_gan_nhat,
           g.dien_tich  AS dt_chup_gan_nhat,
           g.anh_ket_qua AS anh_gan_nhat,
           g.khung_tieu_bieu AS khung_gan_nhat
    FROM khu_vuc kv
    JOIN loai_rau lr ON lr.ma = kv.loai_rau
    LEFT JOIN vuon v ON v.id = kv.vuon_id
    LEFT JOIN lan_do g ON g.id = (
        SELECT id FROM lan_do WHERE khu_vuc_id = kv.id
        ORDER BY thoi_diem DESC, id DESC LIMIT 1)
"""


def _doc_khu_vuc(r):
    """Them 'anh_dai_dien': anh ket qua cua lan do gan nhat (hoac khung
    video dau tien) - dung lam anh thu nho cho the khu vuc trong app."""
    d = dict(r)
    anh = d.pop("anh_gan_nhat", None)
    khung = d.pop("khung_gan_nhat", None)
    if not anh and khung:
        try:
            ds = json.loads(khung)
            anh = ds[0] if ds else None
        except ValueError:
            anh = None
    d["anh_dai_dien"] = anh
    d["goi_y"] = goi_y(d["mat_do_gan_nhat"], d["mat_do_min"], d["mat_do_max"],
                       d["dien_tich"], d.pop("dt_chup_gan_nhat", None))
    return d


def danh_sach_khu_vuc(chu_id, vuon_id=None):
    dk, ts = "kv.chu_id = ?", [chu_id]
    if vuon_id:
        dk += " AND kv.vuon_id = ?"
        ts.append(vuon_id)
    with ket_noi() as c:
        r = c.execute(SQL_KHU_VUC + f" WHERE {dk} ORDER BY v.ten, kv.ten", ts)
        return [_doc_khu_vuc(x) for x in r.fetchall()]


def lay_khu_vuc(khu_vuc_id, chu_id=None):
    """chu_id khac None thi chi tra ve khu vuc cua nguoi do."""
    with ket_noi() as c:
        r = c.execute(SQL_KHU_VUC + " WHERE kv.id = ?", (khu_vuc_id,)).fetchone()
    if r is None or (chu_id is not None and r["chu_id"] != chu_id):
        return None
    return _doc_khu_vuc(r)


def them_khu_vuc(chu_id, vuon_id, ten, loai_rau, dien_tich=None,
                 ngay_trong=None, ghi_chu=""):
    with ket_noi() as c:
        cur = c.execute("""INSERT INTO khu_vuc
                           (ten, loai_rau, dien_tich, ngay_trong, ghi_chu,
                            ngay_tao, vuon_id, chu_id)
                           VALUES (?,?,?,?,?,?,?,?)""",
                        (ten.strip(), loai_rau, dien_tich, ngay_trong, ghi_chu,
                         bay_gio(), vuon_id, chu_id))
        return cur.lastrowid


def sua_khu_vuc(khu_vuc_id, vuon_id, ten, loai_rau, dien_tich=None,
                ngay_trong=None, ghi_chu=""):
    with ket_noi() as c:
        c.execute("""UPDATE khu_vuc SET vuon_id = ?, ten = ?, loai_rau = ?,
                     dien_tich = ?, ngay_trong = ?, ghi_chu = ? WHERE id = ?""",
                  (vuon_id, ten.strip(), loai_rau, dien_tich, ngay_trong,
                   ghi_chu, khu_vuc_id))


def xoa_khu_vuc(khu_vuc_id):
    """Xoa khu vuc va moi lan do cua no. Tra ve tep anh/video can xoa."""
    with ket_noi() as c:
        tep = _tep_cua_lan_do(c, "khu_vuc_id = ?", (khu_vuc_id,))
        c.execute("DELETE FROM khu_vuc WHERE id = ?", (khu_vuc_id,))
    return tep


# ---------------------------------------------------------------------------
# LAN DO
# ---------------------------------------------------------------------------

def luu_lan_do(du_lieu: dict) -> int:
    """Luu mot lan do, tra ve id. Tu sinh canh bao neu ngoai nguong."""
    with ket_noi() as c:
        cur = c.execute(
            """INSERT INTO lan_do
               (ma_phien, thoi_diem, khu_vuc_id, nguoi_do_id, chu_id, loai_rau,
                nguon, so_cay, dien_tich, mat_do, do_che_phu, trang_thai,
                thong_bao, ghi_chu, anh_ket_qua, anh_ban_do, video,
                khung_tieu_bieu, chi_tiet)
               VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (du_lieu["ma_phien"], du_lieu["thoi_diem"],
             du_lieu.get("khu_vuc_id"), du_lieu.get("nguoi_do_id"),
             du_lieu.get("nguoi_do_id"),
             du_lieu["loai_rau"], du_lieu["nguon"], du_lieu["so_cay"],
             du_lieu.get("dien_tich"), du_lieu.get("mat_do"),
             du_lieu.get("do_che_phu"), du_lieu["trang_thai"],
             du_lieu.get("thong_bao"), du_lieu.get("ghi_chu"),
             du_lieu.get("anh_ket_qua"), du_lieu.get("anh_ban_do"),
             du_lieu.get("video"),
             json.dumps(du_lieu.get("khung_tieu_bieu") or []),
             json.dumps(du_lieu.get("chi_tiet") or {}, ensure_ascii=False)),
        )
        lan_do_id = cur.lastrowid

        if du_lieu["trang_thai"] in ("day", "thua"):
            c.execute(
                """INSERT INTO canh_bao (lan_do_id, loai, noi_dung, thoi_diem)
                   VALUES (?,?,?,?)""",
                (lan_do_id, du_lieu["trang_thai"],
                 " ".join(x for x in (du_lieu.get("thong_bao"),
                                      du_lieu.get("goi_y")) if x),
                 du_lieu["thoi_diem"]),
            )
        return lan_do_id


SQL_LAN_DO = """
    SELECT ld.id, ld.ma_phien, ld.thoi_diem, ld.khu_vuc_id, ld.nguoi_do_id,
           ld.loai_rau, ld.nguon, ld.so_cay, ld.dien_tich, ld.mat_do,
           ld.do_che_phu, ld.trang_thai, ld.thong_bao, ld.ghi_chu,
           ld.anh_ket_qua, ld.anh_ban_do, ld.video, ld.khung_tieu_bieu,
           ld.chi_tiet, ld.chu_id, kv.vuon_id, v.ten AS ten_vuon,
           kv.ten AS ten_khu_vuc, nd.ho_ten AS nguoi_do,
           lr.ten AS ten_loai_rau, lr.mat_do_min AS nguong_min,
           lr.mat_do_max AS nguong_max, kv.dien_tich AS dien_tich_khu_vuc
    FROM lan_do ld
    LEFT JOIN khu_vuc kv   ON kv.id = ld.khu_vuc_id
    LEFT JOIN vuon v       ON v.id = kv.vuon_id
    LEFT JOIN nguoi_dung nd ON nd.id = ld.nguoi_do_id
    LEFT JOIN loai_rau lr  ON lr.ma = ld.loai_rau
"""


def _doc_lan_do(r):
    d = dict(r)
    for k, mac_dinh in (("khung_tieu_bieu", []), ("chi_tiet", {})):
        try:
            d[k] = json.loads(d[k]) if d[k] else mac_dinh
        except ValueError:
            d[k] = mac_dinh
    d["goi_y"] = goi_y(d["mat_do"], d["nguong_min"], d["nguong_max"],
                       d["dien_tich_khu_vuc"], d["dien_tich"])
    return d


def lay_lich_su(chu_id, khu_vuc_id=None, gioi_han=100, tu_ngay=None,
                den_ngay=None, nguon=None, vuon_id=None):
    """
    Lich su do cua mot chu vuon, moi nhat truoc.
    tu_ngay / den_ngay: chuoi 'YYYY-MM-DD' (tinh ca ngay den_ngay).
    """
    dk, ts = ["ld.chu_id = ?"], [chu_id]
    if vuon_id:
        dk.append("kv.vuon_id = ?"); ts.append(vuon_id)
    if khu_vuc_id:
        dk.append("ld.khu_vuc_id = ?"); ts.append(khu_vuc_id)
    if tu_ngay:
        dk.append("ld.thoi_diem >= ?"); ts.append(tu_ngay)
    if den_ngay:
        dk.append("ld.thoi_diem < date(?, '+1 day')"); ts.append(den_ngay)
    if nguon:
        dk.append("ld.nguon = ?"); ts.append(nguon)
    where = (" WHERE " + " AND ".join(dk)) if dk else ""
    with ket_noi() as c:
        r = c.execute(SQL_LAN_DO + where +
                      " ORDER BY ld.thoi_diem DESC, ld.id DESC LIMIT ?",
                      (*ts, gioi_han))
        return [_doc_lan_do(x) for x in r.fetchall()]


def lay_lan_do(lan_do_id, chu_id=None):
    with ket_noi() as c:
        r = c.execute(SQL_LAN_DO + " WHERE ld.id = ?", (lan_do_id,)).fetchone()
    if r is None or (chu_id is not None and r["chu_id"] != chu_id):
        return None
    return _doc_lan_do(r)


def lan_do_theo_ma(ma_phien, nguoi_do_id):
    """Tim lan do theo ma (app gui kem khi dong bo lan do offline)."""
    with ket_noi() as c:
        r = c.execute(SQL_LAN_DO + " WHERE ld.ma_phien = ? AND ld.nguoi_do_id = ?",
                      (ma_phien, nguoi_do_id)).fetchone()
    return _doc_lan_do(r) if r else None


def sua_lan_do(lan_do_id, khu_vuc_id, ghi_chu):
    """Doi khu vuc va ghi chu cua lan do (vd ghi 'Luong 1 - giua')."""
    with ket_noi() as c:
        c.execute("UPDATE lan_do SET khu_vuc_id = ?, ghi_chu = ? WHERE id = ?",
                  (khu_vuc_id, ghi_chu, lan_do_id))


def _tep_cua_lan_do(c, dieu_kien, tham_so):
    tep = []
    for r in c.execute(f"""SELECT anh_ket_qua, anh_ban_do, video, khung_tieu_bieu
                           FROM lan_do WHERE {dieu_kien}""", tham_so):
        tep += [r["anh_ket_qua"], r["anh_ban_do"], r["video"]]
        try:
            tep += json.loads(r["khung_tieu_bieu"] or "[]")
        except ValueError:
            pass
    return [t for t in tep if t]


def xoa_lan_do(lan_do_id):
    """Xoa mot lan do. Tra ve tep anh/video can xoa."""
    with ket_noi() as c:
        tep = _tep_cua_lan_do(c, "id = ?", (lan_do_id,))
        c.execute("DELETE FROM lan_do WHERE id = ?", (lan_do_id,))
    return tep


def dien_bien_khu_vuc(khu_vuc_id):  # khu vuc da duoc kiem tra chu truoc
    """Chuoi so lieu theo thoi gian cua mot khu vuc, de ve bieu do."""
    with ket_noi() as c:
        r = c.execute("""
            SELECT thoi_diem, so_cay, mat_do, do_che_phu, trang_thai
            FROM lan_do
            WHERE khu_vuc_id = ?
            ORDER BY thoi_diem ASC, id ASC
        """, (khu_vuc_id,))
        return [dict(x) for x in r.fetchall()]


# ---------------------------------------------------------------------------
# CANH BAO
# ---------------------------------------------------------------------------

SQL_CANH_BAO = """
    SELECT cb.*, ld.khu_vuc_id, kv.ten AS ten_khu_vuc, v.ten AS ten_vuon,
           ld.mat_do, ld.so_cay, ld.ghi_chu
    FROM canh_bao cb
    JOIN lan_do ld ON ld.id = cb.lan_do_id
    LEFT JOIN khu_vuc kv ON kv.id = ld.khu_vuc_id
    LEFT JOIN vuon v ON v.id = kv.vuon_id
"""


def canh_bao_chua_xem(chu_id):
    with ket_noi() as c:
        r = c.execute(SQL_CANH_BAO + " WHERE cb.da_xem = 0 AND ld.chu_id = ?"
                      " ORDER BY cb.thoi_diem DESC", (chu_id,))
        return [dict(x) for x in r.fetchall()]


def tat_ca_canh_bao(chu_id, gioi_han: int = 100):
    with ket_noi() as c:
        r = c.execute(SQL_CANH_BAO + " WHERE ld.chu_id = ?"
                      " ORDER BY cb.thoi_diem DESC LIMIT ?", (chu_id, gioi_han))
        return [dict(x) for x in r.fetchall()]


_CUA_CHU = "lan_do_id IN (SELECT id FROM lan_do WHERE chu_id = ?)"


def danh_dau_da_xem(canh_bao_id: int, chu_id):
    with ket_noi() as c:
        c.execute(f"UPDATE canh_bao SET da_xem = 1 WHERE id = ? AND {_CUA_CHU}",
                  (canh_bao_id, chu_id))


def danh_dau_tat_ca_da_xem(chu_id):
    with ket_noi() as c:
        c.execute(f"UPDATE canh_bao SET da_xem = 1 WHERE da_xem = 0 AND {_CUA_CHU}",
                  (chu_id,))


# ---------------------------------------------------------------------------
# THONG KE
# ---------------------------------------------------------------------------

def thong_ke_chung(chu_id):
    with ket_noi() as c:
        r = c.execute("""
            SELECT COUNT(*)                                      AS tong_lan_do,
                   (SELECT COUNT(*) FROM khu_vuc WHERE chu_id = :chu) AS so_khu_vuc,
                   (SELECT COUNT(*) FROM vuon WHERE chu_id = :chu)    AS so_vuon,
                   SUM(so_cay)                                   AS tong_cay,
                   AVG(mat_do)                                   AS mat_do_tb,
                   AVG(do_che_phu)                               AS che_phu_tb,
                   SUM(trang_thai = 'day')                       AS so_lan_day,
                   SUM(trang_thai = 'thua')                      AS so_lan_thua,
                   SUM(trang_thai = 'dat')                       AS so_lan_dat,
                   SUM(nguon = 'anh')                            AS so_lan_anh,
                   SUM(nguon = 'video')                          AS so_lan_video,
                   SUM(nguon = 'truc_tiep')                      AS so_lan_truc_tiep,
                   MAX(mat_do)                                   AS mat_do_cao,
                   MIN(mat_do)                                   AS mat_do_thap
            FROM lan_do WHERE chu_id = :chu
        """, {"chu": chu_id}).fetchone()
        return {k: (v if v is not None else 0) if k not in
                ("mat_do_tb", "che_phu_tb", "mat_do_cao", "mat_do_thap") else v
                for k, v in dict(r).items()}


# ---------------------------------------------------------------------------
# TONG QUAN CA HE THONG (trang web quan tri)
# ---------------------------------------------------------------------------

def tong_quan_he_thong(so_ngay=14):
    """So lieu cua tat ca nguoi dung, chi trang quan tri moi goi."""
    tu = (datetime.now().date() - timedelta(days=so_ngay - 1)).isoformat()
    with ket_noi() as c:
        d = dict(c.execute("""
            SELECT (SELECT COUNT(*) FROM nguoi_dung)                         AS so_nguoi_dung,
                   (SELECT COUNT(*) FROM nguoi_dung WHERE vai_tro = 'quan_ly') AS so_quan_ly,
                   (SELECT COUNT(*) FROM nguoi_dung WHERE dang_hoat_dong = 0)  AS so_bi_khoa,
                   (SELECT COUNT(*) FROM vuon)                               AS so_vuon,
                   (SELECT COUNT(*) FROM khu_vuc)                            AS so_khu_vuc,
                   (SELECT COUNT(*) FROM lan_do)                             AS so_lan_do,
                   (SELECT COUNT(*) FROM canh_bao WHERE da_xem = 0)          AS canh_bao_chua_xem
        """).fetchone())
        tt = dict(c.execute("SELECT trang_thai, COUNT(*) FROM lan_do "
                            "GROUP BY trang_thai").fetchall())
        ngay = dict(c.execute("SELECT substr(thoi_diem, 1, 10), COUNT(*) FROM lan_do "
                              "WHERE thoi_diem >= ? GROUP BY 1", (tu,)).fetchall())
        gan = c.execute("""
            SELECT ld.id, ld.thoi_diem, ld.nguon, ld.so_cay, ld.mat_do, ld.trang_thai,
                   nd.ho_ten AS nguoi_do, kv.ten AS ten_khu_vuc, v.ten AS ten_vuon,
                   lr.ten AS ten_loai_rau
            FROM lan_do ld
            LEFT JOIN nguoi_dung nd ON nd.id = ld.nguoi_do_id
            LEFT JOIN khu_vuc kv    ON kv.id = ld.khu_vuc_id
            LEFT JOIN vuon v        ON v.id = kv.vuon_id
            LEFT JOIN loai_rau lr   ON lr.ma = ld.loai_rau
            ORDER BY ld.thoi_diem DESC, ld.id DESC LIMIT 10""").fetchall()
    cac_ngay = [(datetime.fromisoformat(tu) + timedelta(days=i)).date().isoformat()
                for i in range(so_ngay)]
    d["trang_thai"] = {k: tt.get(k, 0) for k in ("thua", "dat", "day", "chua_ro")}
    d["theo_ngay"] = [{"ngay": n, "so_lan": ngay.get(n, 0)} for n in cac_ngay]
    d["lan_do_gan_day"] = [dict(x) for x in gan]
    return d
