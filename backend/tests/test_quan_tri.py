"""
Kiem thu ham thong ke cho trang web quan tri.
Chay trong thu muc backend:  python -m unittest discover tests
"""
import os
import sys
import tempfile
import unittest
from datetime import datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import db  # noqa: E402
import tai_khoan  # noqa: E402
from fastapi import HTTPException  # noqa: E402


def bam_nhanh(mk):
    return "x$" + mk


class TestTongQuanHeThong(unittest.TestCase):
    def setUp(self):
        fd, ten = tempfile.mkstemp(suffix=".db")
        os.close(fd)
        self.tep = Path(ten)
        self.cu = db.DUONG_DAN_DB
        db.DUONG_DAN_DB = self.tep
        db.khoi_tao(bam_nhanh)

    def tearDown(self):
        db.DUONG_DAN_DB = self.cu
        self.tep.unlink(missing_ok=True)

    def _them_lan_do(self, chu, kv, trang_thai, ngay):
        return db.luu_lan_do({
            "ma_phien": f"m{kv}{ngay}", "thoi_diem": ngay, "khu_vuc_id": kv,
            "nguoi_do_id": chu, "loai_rau": "xa_lach", "nguon": "anh",
            "so_cay": 10, "mat_do": 20.0, "trang_thai": trang_thai,
            "thong_bao": "thu"})

    def test_csdl_moi_chi_co_tai_khoan_quan_ly(self):
        tq = db.tong_quan_he_thong()
        self.assertEqual(tq["so_nguoi_dung"], 1)
        self.assertEqual(tq["so_quan_ly"], 1)
        self.assertEqual(tq["so_lan_do"], 0)
        self.assertEqual(tq["lan_do_gan_day"], [])
        self.assertEqual(len(tq["theo_ngay"]), 14)

    def test_dem_toan_he_thong_khong_loc_theo_chu(self):
        a = db.them_nguoi_dung("a", bam_nhanh("123456"), "A", "nguoi_dung")
        b = db.them_nguoi_dung("b", bam_nhanh("123456"), "B", "nguoi_dung")
        db.sua_nguoi_dung(b, dang_hoat_dong=0)
        kv_a = db.them_khu_vuc(a, db.them_vuon(a, "Vuon A"), "Khu A", "xa_lach")
        kv_b = db.them_khu_vuc(b, db.them_vuon(b, "Vuon B"), "Khu B", "xa_lach")
        hom_nay = datetime.now().isoformat(timespec="seconds")
        self._them_lan_do(a, kv_a, "thua", hom_nay)
        self._them_lan_do(b, kv_b, "dat", hom_nay)

        tq = db.tong_quan_he_thong()
        self.assertEqual(tq["so_nguoi_dung"], 3)
        self.assertEqual(tq["so_bi_khoa"], 1)
        self.assertEqual(tq["so_vuon"], 2)
        self.assertEqual(tq["so_khu_vuc"], 2)
        self.assertEqual(tq["so_lan_do"], 2)
        self.assertEqual(tq["canh_bao_chua_xem"], 1)
        self.assertEqual(tq["trang_thai"], {"thua": 1, "dat": 1, "day": 0, "chua_ro": 0})
        self.assertEqual(tq["theo_ngay"][-1]["so_lan"], 2)
        self.assertEqual(len(tq["lan_do_gan_day"]), 2)

    def test_lan_do_cu_hon_14_ngay_khong_vao_bieu_do(self):
        a = db.them_nguoi_dung("a", bam_nhanh("123456"), "A", "nguoi_dung")
        kv = db.them_khu_vuc(a, db.them_vuon(a, "V"), "K", "xa_lach")
        cu = (datetime.now() - timedelta(days=20)).isoformat(timespec="seconds")
        self._them_lan_do(a, kv, "dat", cu)
        tq = db.tong_quan_he_thong()
        self.assertEqual(tq["so_lan_do"], 1)
        self.assertEqual(sum(x["so_lan"] for x in tq["theo_ngay"]), 0)

    def test_lan_do_gan_day_toi_da_10_moi_nhat_truoc(self):
        a = db.them_nguoi_dung("a", bam_nhanh("123456"), "A", "nguoi_dung")
        kv = db.them_khu_vuc(a, db.them_vuon(a, "V"), "K", "xa_lach")
        goc = datetime.now() - timedelta(hours=20)
        for i in range(12):
            self._them_lan_do(a, kv, "dat",
                              (goc + timedelta(minutes=i)).isoformat(timespec="seconds"))
        ds = db.tong_quan_he_thong()["lan_do_gan_day"]
        self.assertEqual(len(ds), 10)
        self.assertGreater(ds[0]["thoi_diem"], ds[-1]["thoi_diem"])
        self.assertEqual(ds[0]["nguoi_do"], "A")
        self.assertNotIn("mat_khau", ds[0])

    def test_trang_thai_tinh_ca_chua_ro(self):
        a = db.them_nguoi_dung("a", bam_nhanh("123456"), "A", "nguoi_dung")
        kv = db.them_khu_vuc(a, db.them_vuon(a, "V"), "K", "xa_lach")
        self._them_lan_do(a, kv, "chua_ro", db.bay_gio())
        tq = db.tong_quan_he_thong()
        self.assertEqual(tq["trang_thai"]["chua_ro"], 1)
        self.assertEqual(sum(tq["trang_thai"].values()), tq["so_lan_do"])


class TestQuyenTongQuan(unittest.TestCase):
    """/he-thong/tong-quan chi cho quan ly: khong token 401, nguoi dung 403."""
    setUp = TestTongQuanHeThong.setUp
    tearDown = TestTongQuanHeThong.tearDown

    def _phien(self, nd_id):
        tk = f"tk{nd_id}"
        han = (datetime.now() + timedelta(hours=1)).isoformat(timespec="seconds")
        db.tao_phien(tk, nd_id, han)
        return tk

    def _ma_loi(self, ham, *ts):
        with self.assertRaises(HTTPException) as cm:
            ham(*ts)
        return cm.exception.status_code

    def test_khong_token_bi_401(self):
        self.assertEqual(self._ma_loi(tai_khoan.nguoi_dung_hien_tai, None, None), 401)

    def test_nguoi_dung_thuong_bi_403(self):
        a = db.them_nguoi_dung("a", bam_nhanh("123456"), "A", "nguoi_dung")
        nd = tai_khoan.nguoi_dung_hien_tai(f"Bearer {self._phien(a)}", None)
        self.assertEqual(self._ma_loi(tai_khoan.can_quan_ly, nd), 403)

    def test_quan_ly_bi_khoa_bi_401(self):
        tk = self._phien(1)
        db.them_nguoi_dung("ql2", bam_nhanh("123456"), "QL2", "quan_ly")
        db.sua_nguoi_dung(1, dang_hoat_dong=0)
        self.assertEqual(self._ma_loi(tai_khoan.nguoi_dung_hien_tai, f"Bearer {tk}", None), 401)


if __name__ == "__main__":
    unittest.main()
