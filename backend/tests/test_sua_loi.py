"""
Kiem thu cac loi da sua sau dot ra soat (khoa mo hinh, anh qua lon,
chan tai len khi chua dang nhap, bao cao PDF, mat do 0...).
Khong can GPU hay mo hinh that: torch va ultralytics duoc thay bang ban gia.
Chay trong thu muc backend:  python -m unittest discover tests
"""
import asyncio
import io
import json
import os
import sys
import tempfile
import threading
import time
import types
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
if "torch" not in sys.modules:
    _t = types.ModuleType("torch")
    _t.cuda = types.SimpleNamespace(is_available=lambda: False)
    sys.modules["torch"] = _t
if "ultralytics" not in sys.modules:
    _u = types.ModuleType("ultralytics")
    _u.YOLO = object
    sys.modules["ultralytics"] = _u

import numpy as np  # noqa: E402
from fastapi import HTTPException  # noqa: E402
from PIL import Image  # noqa: E402

import bao_cao  # noqa: E402
import db  # noqa: E402
import dem_cay  # noqa: E402
import main  # noqa: E402
import thong_ke  # noqa: E402


def bam_nhanh(mk):
    return "x$" + mk


class CsdlTam(unittest.TestCase):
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


def goi_asgi(path, method="GET", headers=None, than=b""):
    """Goi thang ung dung ASGI (khong can httpx). Tra ve (ma, header, da_doc_than)."""
    da_doc = {"than": False}
    kq = {"ma": None, "header": {}}

    async def nhan():
        da_doc["than"] = True
        return {"type": "http.request", "body": than, "more_body": False}

    async def gui(msg):
        if msg["type"] == "http.response.start":
            kq["ma"] = msg["status"]
            kq["header"] = {k.decode().lower(): v.decode() for k, v in msg["headers"]}

    scope = {"type": "http", "asgi": {"version": "3.0"}, "http_version": "1.1",
             "method": method, "scheme": "http", "path": path, "raw_path": path.encode(),
             "query_string": b"", "root_path": "", "server": ("test", 80),
             "client": ("127.0.0.1", 1),
             "headers": [(k.lower().encode(), v.encode()) for k, v in (headers or {}).items()]}
    asyncio.run(main.app(scope, nhan, gui))
    return kq["ma"], kq["header"], da_doc["than"]


class TestKhoaMoHinh(unittest.TestCase):
    """C1: hai yeu cau khong duoc dung chung mot mo hinh cung luc."""

    def test_dem_tren_anh_khong_chay_song_song(self):
        dang_chay = {"n": 0, "lon_nhat": 0}
        khoa = threading.Lock()

        class MoHinhGia:
            def predict(self, *a, **k):
                with khoa:
                    dang_chay["n"] += 1
                    dang_chay["lon_nhat"] = max(dang_chay["lon_nhat"], dang_chay["n"])
                time.sleep(0.05)
                with khoa:
                    dang_chay["n"] -= 1
                return [types.SimpleNamespace(masks=None, boxes=None)]

        m = MoHinhGia()
        anh = np.zeros((64, 64, 3), np.uint8)
        ds = [threading.Thread(target=dem_cay.dem_tren_anh, args=(m, anh)) for _ in range(4)]
        for t in ds:
            t.start()
        for t in ds:
            t.join()
        self.assertEqual(dang_chay["lon_nhat"], 1)


class TestDocAnh(unittest.TestCase):
    """H2: anh qua nhieu diem anh bi tu choi truoc khi giai ma."""

    def test_anh_qua_lon_bi_tu_choi(self):
        buf = io.BytesIO()
        Image.new("1", (9000, 9000)).save(buf, "PNG")
        with self.assertRaises(HTTPException) as cm:
            main._doc_anh(buf.getvalue())
        self.assertEqual(cm.exception.status_code, 413)

    def test_anh_binh_thuong_van_doc_duoc(self):
        buf = io.BytesIO()
        Image.new("RGB", (40, 30), "green").save(buf, "JPEG")
        self.assertEqual(main._doc_anh(buf.getvalue()).shape, (30, 40, 3))


class TestChanTaiLen(CsdlTam):
    """H1: tai len khi chua dang nhap hoac qua lon bi chan truoc khi doc than."""

    def test_chua_dang_nhap_bi_401_ma_khong_doc_than(self):
        ma, _, da_doc = goi_asgi("/dem", "POST", {
            "content-type": "multipart/form-data; boundary=x", "content-length": "100"})
        self.assertEqual(ma, 401)
        self.assertFalse(da_doc)

    def test_qua_lon_bi_413(self):
        from datetime import datetime, timedelta
        han = (datetime.now() + timedelta(hours=1)).isoformat(timespec="seconds")
        db.tao_phien("tk1", 1, han)
        ma, _, da_doc = goi_asgi("/dem", "POST", {
            "authorization": "Bearer tk1",
            "content-type": "multipart/form-data; boundary=x",
            "content-length": str(2 * 1024 ** 3)})
        self.assertEqual(ma, 413)
        self.assertFalse(da_doc)


class TestTrangQuanTri(unittest.TestCase):
    """N7: trang quan tri khong cho nhung vao trang khac."""

    def test_co_header_chong_nhung(self):
        ma, h, _ = goi_asgi("/quan-tri/")
        self.assertEqual(ma, 200)
        self.assertEqual(h.get("x-frame-options"), "DENY")
        self.assertEqual(h.get("x-content-type-options"), "nosniff")


class TestLoi500(CsdlTam):
    """M5: du lieu sai tra 400/404 chu khong phai 500."""

    def test_ngay_sai_dinh_dang_bi_400(self):
        with self.assertRaises(HTTPException) as cm:
            thong_ke._du_lieu_bao_cao(1, None, "19-12-2026", None, "")
        self.assertEqual(cm.exception.status_code, 400)

    def test_thu_nho_ten_thu_muc_bi_404(self):
        with self.assertRaises(HTTPException) as cm:
            main.thu_nho("..")
        self.assertEqual(cm.exception.status_code, 404)


class TestBaoCao(unittest.TestCase):
    def _lan_do(self, **them):
        r = {"thoi_diem": "2026-12-19T08:00:00", "ten_khu_vuc": "Luong <A & B",
             "ten_vuon": "Vuon <b>", "ten_loai_rau": "Xa lach", "loai_rau": "xa_lach",
             "nguon": "anh", "nguoi_do": "A", "so_cay": 0, "dien_tich": 4.0,
             "mat_do": 0.0, "do_che_phu": 0.0, "trang_thai": "thua",
             "ghi_chu": "chu <font ma>", "anh_ket_qua": None, "anh_ban_do": None}
        r.update(them)
        return r

    def test_pdf_khong_loi_voi_ky_tu_dac_biet(self):
        """M2: ten khu vuc, ghi chu co dau < & khong lam hong PDF."""
        ds = [self._lan_do(), self._lan_do(ten_khu_vuc="Khu 2", thoi_diem="2026-12-18T08:00:00")]
        pdf = bao_cao.tao_pdf(ds, None, None, list(bao_cao.NOI_DUNG), "Nguoi <lap>", "Toan bo")
        self.assertTrue(pdf[:4] == b"%PDF")

    def test_mat_do_bang_0_van_hien(self):
        """M7: mat do 0 (khong dem duoc cay) khong bi coi la chua co."""
        ds = [self._lan_do()]
        orig = db.lay_lich_su
        db.lay_lich_su = lambda *a, **k: ds
        try:
            nd = {"id": 1, "ho_ten": "A"}
            txt = thong_ke.bao_cao_tom_tat(None, nd)["noi_dung"]
        finally:
            db.lay_lich_su = orig
        self.assertIn("Mật độ trung bình: 0.0", txt)
        self.assertIn("0 cây/m²", txt)


class TestDongBo(CsdlTam):
    """Lan do offline gui len khi co mang: dung ma rieng de khong luu trung."""

    def _luu(self, ma):
        return db.luu_lan_do({"ma_phien": ma, "thoi_diem": "2026-12-20T08:00:00",
                              "nguoi_do_id": 1, "loai_rau": "xa_lach", "nguon": "anh",
                              "so_cay": 5, "trang_thai": "chua_ro"})

    def test_tim_lai_lan_do_theo_ma(self):
        i = self._luu("a1b2c3d4e5f6")
        self.assertEqual(main._lan_do_da_gui("a1b2c3d4e5f6", 1)["id"], i)
        self.assertIsNone(main._lan_do_da_gui("a1b2c3d4e5f6", 2))   # nguoi khac
        self.assertIsNone(main._lan_do_da_gui("", 1))

    def test_ma_phien_sai_dinh_dang_bi_400(self):
        for ma in ("../../x", "ABC", "a1b2c3d4e5f6a1b2c3"):
            with self.assertRaises(HTTPException) as cm:
                main._kiem_tra_ma_phien(ma)
            self.assertEqual(cm.exception.status_code, 400)
        self.assertEqual(main._kiem_tra_ma_phien("a1b2c3d4e5f6"), "a1b2c3d4e5f6")
        self.assertIsNone(main._kiem_tra_ma_phien(""))

    def test_luu_ca_khu_vuc_dung_gio_chup(self):
        """Video offline gui len luu dung gio quay, khong phai gio gui."""
        import mat_do
        lr = db.lay_loai_rau("xa_lach")
        tt = {"trung_binh_moi_khung": 2.0, "loai_cay": None}
        orig = mat_do.mat_do_theo_doan
        mat_do.mat_do_theo_doan = lambda *a, **k: []
        try:
            kq = main._luu_ket_qua_ca_khu_vuc(
                "a1b2c3d4e5f6", "video", 4, tt, [], [2, 2], None,
                nguoi_do_id=1, khu_vuc_id=None, loai_rau=lr,
                luc_chup="2026-12-19T07:30:00")
        finally:
            mat_do.mat_do_theo_doan = orig
        self.assertEqual(kq["thoi_diem"], "2026-12-19T07:30:00")
        self.assertEqual(main._lan_do_da_gui("a1b2c3d4e5f6", 1)["id"], kq["id"])

    def test_luu_ket_qua_dem_truc_tiep_offline(self):
        """Dem truc tiep offline: app gui so lieu, may chu tu danh gia nguong."""
        kq = main._luu_truc_tiep_offline(
            ma="b1b2c3d4e5f6", luc_chup=None, so_cay=40, trung_binh=8.0,
            loai_cay="xa_lach", che_phu=42.0, khu_vuc_id="", anh_bgr=None, nguoi_do_id=1,
            che_do_dien_tich="nhap_tay", chieu_cao_nguoi_cm=165, dien_tich_m2=0.5)
        self.assertEqual(kq["nguon"], "truc_tiep")
        self.assertEqual(kq["so_cay"], 40)
        self.assertEqual(kq["do_che_phu"], 42.0)
        self.assertEqual(kq["mat_do"], 16.0)          # 8 cay moi khung / 0,5 m2
        self.assertTrue(kq["chi_tiet"]["dem_tren_dien_thoai"])
        self.assertIn(kq["trang_thai"], ("thua", "dat", "day"))

    def test_so_lieu_truc_tiep_offline_sai_bi_400(self):
        for so_cay, tb in ((-1, 1.0), (10, -2.0), (100000, 1.0)):
            with self.assertRaises(HTTPException) as cm:
                main._kiem_tra_so_lieu_offline(so_cay, tb)
            self.assertEqual(cm.exception.status_code, 400)

    def test_thoi_diem_chup(self):
        from datetime import datetime, timedelta
        hom_qua = (datetime.now() - timedelta(days=1)).isoformat(timespec="seconds")
        self.assertEqual(main._kiem_tra_thoi_diem(hom_qua), hom_qua)
        self.assertIsNone(main._kiem_tra_thoi_diem(""))
        mai = (datetime.now() + timedelta(days=1)).isoformat(timespec="seconds")
        for sai in ("hom qua", mai, "2020-01-01T00:00:00"):
            with self.assertRaises(HTTPException):
                main._kiem_tra_thoi_diem(sai)


if __name__ == "__main__":
    unittest.main()
