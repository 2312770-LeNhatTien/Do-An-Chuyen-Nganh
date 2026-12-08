"""
Thong tin mo hinh AI cho trang Cai dat > Mo hinh AI trong app.

So lieu huan luyen (mAP, so epoch, ngay train...) doc thang tu tep best.pt
nen thay mo hinh moi la app tu hien so moi. Thong tin bo du lieu ghi trong
config.BO_DU_LIEU.
"""
from functools import lru_cache

import torch
from fastapi import APIRouter, Depends

import config
import db
from tai_khoan import nguoi_dung_hien_tai

router = APIRouter(tags=["Mô hình"])
thiet_bi = ""          # main.py gan khi nap mo hinh, vd "best.pt trên GPU ..."


@lru_cache(maxsize=1)
def _doc_best_pt(mtime):
    """Doc mot lan, chi doc lai khi tep best.pt doi (mtime khac)."""
    ck = torch.load(config.DUONG_DAN_MODEL, map_location="cpu",
                    weights_only=False)
    m = ck.get("model") or ck.get("ema")
    ten_lop = dict(getattr(m, "names", {}) or {})
    so_tham_so = sum(p.numel() for p in m.parameters()) if m is not None else 0
    return {
        "lop": ten_lop,
        "so_tham_so": so_tham_so,
        "tham_so": ck.get("train_args", {}) or {},
        "chi_so": ck.get("train_metrics", {}) or {},
        "ngay": (ck.get("date") or "")[:10],
        "ban_ultralytics": ck.get("version", ""),
    }


def _so(v, le=3):
    return round(float(v), le) if v is not None else None


@router.get("/mo-hinh")
def thong_tin_mo_hinh(_=Depends(nguoi_dung_hien_tai)):
    """Mô hình, bộ dữ liệu, loại cây nhận ra được, kết quả đánh giá, giấy phép."""
    pt = _doc_best_pt(config.DUONG_DAN_MODEL.stat().st_mtime)
    ts, cs = pt["tham_so"], pt["chi_so"]
    danh_muc = {r["ma"]: r for r in db.danh_sach_loai_rau()}
    loai_cay = [{
        "lop": i,
        "ma": ma,
        "ten": danh_muc[ma]["ten"] if ma in danh_muc else None,
        "co_trong_danh_muc": ma in danh_muc,
        "mat_do_min": danh_muc.get(ma, {}).get("mat_do_min"),
        "mat_do_max": danh_muc.get(ma, {}).get("mat_do_max"),
    } for i, ma in sorted(pt["lop"].items())]

    return {
        "mo_hinh": {
            "ten": "YOLO11n-seg (phân đoạn từng cây)",
            "tep": config.DUONG_DAN_MODEL.name,
            "dung_luong_mb": round(config.DUONG_DAN_MODEL.stat().st_size / 2**20, 1),
            "so_tham_so": pt["so_tham_so"],
            "thiet_bi": thiet_bi,
            "ngay_huan_luyen": pt["ngay"],
        },
        "huan_luyen": {
            "so_epoch": ts.get("epochs"),
            "kich_thuoc_anh": ts.get("imgsz"),
            "batch": ts.get("batch"),
            "noi_huan_luyen": "Google Colab (GPU T4)",
        },
        "danh_gia": {
            "map50": _so(cs.get("metrics/mAP50(M)")),
            "map50_95": _so(cs.get("metrics/mAP50-95(M)")),
            "precision": _so(cs.get("metrics/precision(M)")),
            "recall": _so(cs.get("metrics/recall(M)")),
        },
        "bo_du_lieu": config.BO_DU_LIEU,
        "loai_cay": loai_cay,
        "nguong_tin_cay_mac_dinh": config.CONF_MIN,
        "giay_phep": [
            {"ten": "Mô hình YOLO11 (Ultralytics)", "giay_phep": "AGPL-3.0"},
            {"ten": "Bộ dữ liệu ảnh rau", "giay_phep": config.BO_DU_LIEU["giay_phep"]},
            {"ten": "Phông chữ Be Vietnam Pro", "giay_phep": "SIL Open Font License 1.1"},
        ],
    }
