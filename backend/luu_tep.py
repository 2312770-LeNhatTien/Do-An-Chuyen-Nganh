"""
Luu va xoa tep ket qua (anh, video).

Anh ket qua luu trong ket_qua/, video trong video_ra/. Co so du lieu chi
giu duong dan dang "/anh/<ten>" hoac "/video/<ten>" - app ghep voi dia chi
may chu de tai ve. Ten tep ngau nhien nen khong doan duoc.
"""
import shutil
import subprocess
from pathlib import Path

import cv2

import config


def luu_anh(anh_bgr, ten_tep: str, chat_luong=85) -> str:
    config.THU_MUC_ANH_RA.mkdir(exist_ok=True)
    cv2.imwrite(str(config.THU_MUC_ANH_RA / ten_tep), anh_bgr,
                [cv2.IMWRITE_JPEG_QUALITY, chat_luong])
    return f"/anh/{ten_tep}"


def duong_dan_video(ten_tep: str) -> str:
    return f"/video/{ten_tep}"


def _tep_that(duong_dan: str):
    if duong_dan.startswith("/anh/"):
        return config.THU_MUC_ANH_RA / Path(duong_dan).name
    if duong_dan.startswith("/video/"):
        return config.THU_MUC_VIDEO_RA / Path(duong_dan).name
    return None


def xoa_tep(ds_duong_dan):
    for d in ds_duong_dan or []:
        p = _tep_that(d)
        if p is not None:
            p.unlink(missing_ok=True)
            # ca anh thu nho da tao cho anh nay
            for nho in (config.THU_MUC_ANH_RA / "_nho").glob(f"*_{p.name}"):
                nho.unlink(missing_ok=True)


def _tim_ffmpeg():
    """ffmpeg di kem thu vien imageio-ffmpeg, khong phai cai rieng."""
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except Exception:
        return shutil.which("ffmpeg")


def chuyen_h264(duong_dan: Path) -> bool:
    """
    Chuyen video sang chuan H.264.

    OpenCV chi ghi duoc video ma 'mp4v' (MPEG-4 Part 2). Chrome, Edge va
    trinh phat video trong app Android deu khong phat duoc ma nay. H.264 thi
    moi noi deu phat duoc. Neu khong co ffmpeg thi giu nguyen video cu.
    """
    ffmpeg = _tim_ffmpeg()
    if not ffmpeg or not duong_dan.exists():
        return False
    tam = duong_dan.with_suffix(".h264.mp4")
    try:
        subprocess.run(
            [ffmpeg, "-y", "-loglevel", "error", "-i", str(duong_dan),
             "-c:v", "libx264", "-preset", "veryfast", "-crf", "26",
             "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(tam)],
            check=True, timeout=600)
        tam.replace(duong_dan)
        return True
    except Exception as e:
        print(f"Không chuyển được video sang H.264: {e}")
        tam.unlink(missing_ok=True)
        return False
