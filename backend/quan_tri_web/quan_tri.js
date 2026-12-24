// Trang web quan tri: goi lai API cua may chu, chi tai khoan quan ly dung duoc.
// Chu do nguoi dung nhap luon dat bang textContent (ham el) de chan XSS.

const TEN_TT = { dat: "Phù hợp", thua: "Quá thưa", day: "Quá dày", chua_ro: "Chưa rõ" };
const TEN_NGUON = { anh: "Ảnh", video: "Video", truc_tiep: "Trực tiếp" };
let token = sessionStorage.getItem("token");
let toi = null;

// ---------------------------------------------------------------- tien ich

function el(the, thuoc_tinh = {}, ...con) {
  const e = document.createElement(the);
  for (const [k, v] of Object.entries(thuoc_tinh)) {
    if (v === null || v === undefined || v === false) continue;
    if (k === "lop") e.className = v;
    else if (k === "style") e.style.cssText = v; // gan qua CSSOM nen CSP khong chan
    else if (k.startsWith("on")) e.addEventListener(k.slice(2), v);
    else e.setAttribute(k, v === true ? "" : v);
  }
  for (const c of con.flat()) {
    if (c !== null && c !== undefined && c !== false) e.append(c);
  }
  return e;
}

async function api(phuong_thuc, duong_dan, du_lieu) {
  const tuy_chon = { method: phuong_thuc, headers: { Authorization: "Bearer " + token } };
  if (du_lieu !== undefined) {
    tuy_chon.headers["Content-Type"] = "application/json";
    tuy_chon.body = JSON.stringify(du_lieu);
  }
  const r = await fetch(duong_dan, tuy_chon);
  if (r.status === 401 && duong_dan !== "/dang-nhap") {
    thoat();
    throw new Error("Phiên đăng nhập đã hết, hãy đăng nhập lại");
  }
  const kq = await r.json().catch(() => ({}));
  if (!r.ok) {
    throw new Error(typeof kq.detail === "string" ? kq.detail : "Dữ liệu chưa hợp lệ, kiểm tra lại các ô");
  }
  return kq;
}

function bao(chu, loi = false) {
  const tb = document.getElementById("thong-bao");
  tb.textContent = chu;
  tb.className = "thong-bao hien" + (loi ? " loi-tb" : "");
  clearTimeout(bao.hen);
  bao.hen = setTimeout(() => (tb.className = "thong-bao"), 3000);
}

const so = (x, le = 0) => (x === null || x === undefined ? "—"
  : Number(x).toLocaleString("vi-VN", { maximumFractionDigits: le }));
const ngayGio = (s) => {
  const d = new Date(s);
  const hai = (n) => String(n).padStart(2, "0");
  return `${hai(d.getDate())}/${hai(d.getMonth() + 1)} ${hai(d.getHours())}:${hai(d.getMinutes())}`;
};
const ngay = (s) => (s ? s.slice(0, 10).split("-").reverse().join("/") : "—");
const nhanTT = (tt) => el("span", { lop: "nhan-mau " + (TEN_TT[tt] ? tt : "xam") }, TEN_TT[tt] || "Chưa rõ");

// ---------------------------------------------------------------- dang nhap

async function dangNhap(e) {
  e.preventDefault();
  const f = e.target;
  const loi = document.getElementById("loi-dang-nhap");
  loi.textContent = "";
  f.querySelector("button").disabled = true;
  try {
    const kq = await api("POST", "/dang-nhap", { ten_dang_nhap: f.ten.value.trim(), mat_khau: f.mk.value });
    token = kq.token;
    const nd = await api("GET", "/toi");
    if (nd.vai_tro !== "quan_ly") {
      await api("POST", "/dang-xuat").catch(() => {});
      token = null;
      throw new Error("Tài khoản này không có quyền quản lý");
    }
    sessionStorage.setItem("token", token);
    f.reset();
    vaoTrang(nd);
  } catch (err) {
    loi.textContent = err.message;
  } finally {
    f.querySelector("button").disabled = false;
  }
}

function vaoTrang(nd) {
  toi = nd;
  document.getElementById("ten-toi").textContent = nd.ho_ten;
  document.getElementById("man-dang-nhap").hidden = true;
  document.getElementById("man-chinh").hidden = false;
  moTrang();
}

function thoat() {
  if (token) api("POST", "/dang-xuat").catch(() => {});
  token = null;
  toi = null;
  sessionStorage.removeItem("token");
  document.getElementById("man-chinh").hidden = true;
  document.getElementById("man-dang-nhap").hidden = false;
}

// ---------------------------------------------------------------- dieu huong

const TRANG = { "tong-quan": veTongQuan, "nguoi-dung": veNguoiDung, "loai-cay": veLoaiCay };

async function moTrang() {
  if (!toi) return;
  const h = location.hash.slice(1);
  const ten = Object.hasOwn(TRANG, h) ? h : "tong-quan";
  document.querySelectorAll("nav a").forEach((a) => {
    if (a.dataset.trang === ten) a.setAttribute("aria-current", "page");
    else a.removeAttribute("aria-current");
  });
  const nd = document.getElementById("noi-dung");
  nd.replaceChildren(el("div", { lop: "cho-tai", role: "status", "aria-label": "Đang tải" },
    el("span"), el("span"), el("span")));
  try {
    nd.replaceChildren(...(await TRANG[ten]()));
  } catch (err) {
    nd.replaceChildren(el("div", { lop: "the" },
      el("p", { lop: "loi" }, err.message),
      el("button", { lop: "nut", type: "button", onclick: moTrang }, "Thử lại")));
  }
  nd.focus();
}

const dauTrang = (tieu_de, phu, ...nut) =>
  el("div", { lop: "dau-trang" }, el("div", {}, el("h2", {}, tieu_de), el("p", { lop: "phu" }, phu)), ...nut);

// ---------------------------------------------------------------- tong quan

async function veTongQuan() {
  const d = await api("GET", "/he-thong/tong-quan");
  return [
    dauTrang("Tổng quan hệ thống", "Số liệu của tất cả tài khoản"),
    el("div", { lop: "luoi-so" },
      oSo(d.so_nguoi_dung, "tài khoản", `${d.so_quan_ly} quản lý · ${d.so_bi_khoa} bị khoá`),
      oSo(d.so_vuon, "vườn"),
      oSo(d.so_khu_vuc, "khu vực"),
      oSo(d.so_lan_do, "lần đo"),
      oSo(d.canh_bao_chua_xem, "cảnh báo chưa xem", null, d.canh_bao_chua_xem > 0)),
    el("div", { lop: "hai-cot" }, bieuDoNgay(d.theo_ngay), tiLeTrangThai(d.trang_thai)),
    el("h3", { lop: "ten-bang" }, "Lần đo mới nhất"), bangLanDo(d.lan_do_gan_day),
  ];
}

function oSo(gt, nhan, phu, canh_bao = false) {
  return el("div", { lop: "o-so" + (canh_bao ? " canh-bao" : "") },
    el("span", { lop: "gia-tri so" }, so(gt)),
    el("span", { lop: "nhan" }, nhan),
    phu ? el("p", { lop: "phu nho" }, phu) : null);
}

function bieuDoNgay(ds) {
  const lon = Math.max(1, ...ds.map((x) => x.so_lan));
  const tong = ds.reduce((s, x) => s + x.so_lan, 0);
  return el("div", { lop: "the" },
    el("h3", {}, `Lần đo 14 ngày gần nhất · ${so(tong)} lần`),
    el("div", { lop: "bieu-do", role: "img", "aria-label": ds.map((x) => `${ngay(x.ngay)}: ${x.so_lan} lần`).join(", ") },
      ds.map((x) => el("div", { lop: "cot" },
        el("span", { lop: "gt so" }, x.so_lan ? String(x.so_lan) : ""),
        el("span", { lop: "than-cot" + (x.so_lan ? "" : " rong"), style: `height:${(x.so_lan / lon) * 100}%` }),
        el("span", { lop: "ngay" }, x.ngay.slice(8, 10))))));
}

function tiLeTrangThai(tt) {
  const tong = tt.thua + tt.dat + tt.day + (tt.chua_ro || 0);
  const mau = { dat: "var(--dat)", thua: "var(--thua)", day: "var(--day)", chua_ro: "var(--chu-nhat)" };
  const cac = ["dat", "thua", "day"].concat(tt.chua_ro ? ["chua_ro"] : []);
  return el("div", { lop: "the" },
    el("h3", {}, "Tình trạng các lần đo"),
    el("div", { lop: "thanh-ti-le", "aria-hidden": "true" },
      cac.map((k) => el("span", { style: `width:${tong ? (tt[k] / tong) * 100 : 0}%;background:${mau[k]}` }))),
    el("ul", { lop: "chu-giai" },
      cac.map((k) => el("li", {},
        el("span", { lop: "cham", style: `background:${mau[k]}` }), TEN_TT[k],
        el("b", { lop: "so" }, `${so(tt[k])} (${tong ? Math.round((tt[k] / tong) * 100) : 0}%)`)))));
}

function bangLanDo(ds) {
  if (!ds.length) return el("div", { lop: "bang-bao" }, el("p", { lop: "trong" }, "Chưa có lần đo nào."));
  return el("div", { lop: "bang-bao" }, el("table", {},
    el("thead", {}, el("tr", {}, ["Thời gian", "Người đo", "Khu vực", "Loại cây", "Nguồn"].map((t) => el("th", {}, t)),
      el("th", { lop: "so" }, "Số cây"), el("th", { lop: "so" }, "Mật độ"), el("th", {}, "Tình trạng"))),
    el("tbody", {}, ds.map((l) => el("tr", {},
      el("td", {}, ngayGio(l.thoi_diem)),
      el("td", {}, l.nguoi_do || "—"),
      el("td", {}, l.ten_khu_vuc ? (l.ten_vuon ? `${l.ten_vuon} · ${l.ten_khu_vuc}` : l.ten_khu_vuc) : "Không thuộc khu vực"),
      el("td", {}, l.ten_loai_rau || "—"),
      el("td", {}, TEN_NGUON[l.nguon] || l.nguon),
      el("td", { lop: "so" }, so(l.so_cay)),
      el("td", { lop: "so" }, l.mat_do === null ? "—" : `${Number(l.mat_do).toLocaleString("vi-VN", { minimumFractionDigits: 1, maximumFractionDigits: 1 })} cây/m²`),
      el("td", {}, nhanTT(l.trang_thai)))))));
}

// ---------------------------------------------------------------- nguoi dung

const loc_nd = { tim: "", vai_tro: "", trang_thai: "" };

async function veNguoiDung() {
  const ds = await api("GET", "/nguoi-dung");
  const bang = el("div");
  const veLai = () => bang.replaceChildren(bangNguoiDung(locNguoiDung(ds)));
  veLai();
  return [
    dauTrang("Người dùng", `${ds.length} tài khoản`,
      el("button", { lop: "nut chinh", type: "button", onclick: () => suaNguoiDung() }, "Thêm tài khoản")),
    el("div", { lop: "cong-cu" },
      el("input", { type: "search", placeholder: "Tìm theo tên, tên đăng nhập, email", "aria-label": "Tìm người dùng",
        value: loc_nd.tim, oninput: (e) => { loc_nd.tim = e.target.value; veLai(); } }),
      chonLoc("Vai trò", "vai_tro", [["", "Mọi vai trò"], ["quan_ly", "Quản lý"], ["nguoi_dung", "Người dùng"]], veLai),
      chonLoc("Trạng thái", "trang_thai", [["", "Mọi trạng thái"], ["1", "Đang hoạt động"], ["0", "Đã khoá"]], veLai)),
    bang,
  ];
}

function chonLoc(nhan, khoa, lua_chon, veLai) {
  return el("select", { "aria-label": nhan, onchange: (e) => { loc_nd[khoa] = e.target.value; veLai(); } },
    lua_chon.map(([gt, chu]) => el("option", { value: gt, selected: loc_nd[khoa] === gt }, chu)));
}

function locNguoiDung(ds) {
  const tim = loc_nd.tim.trim().toLowerCase();
  return ds.filter((n) =>
    (!tim || `${n.ho_ten} ${n.ten_dang_nhap || ""} ${n.email || ""}`.toLowerCase().includes(tim)) &&
    (!loc_nd.vai_tro || n.vai_tro === loc_nd.vai_tro) &&
    (!loc_nd.trang_thai || String(Number(n.dang_hoat_dong)) === loc_nd.trang_thai));
}

function bangNguoiDung(ds) {
  if (!ds.length) return el("div", { lop: "bang-bao" }, el("p", { lop: "trong" }, "Không có tài khoản nào khớp."));
  return el("div", { lop: "bang-bao" }, el("table", {},
    el("thead", {}, el("tr", {}, el("th", {}, "Người dùng"), el("th", {}, "Vai trò"),
      el("th", { lop: "so" }, "Vườn"), el("th", { lop: "so" }, "Lần đo"), el("th", {}, "Trạng thái"),
      el("th", {}, "Ngày tạo"), el("th", { lop: "so" }, "Thao tác"))),
    el("tbody", {}, ds.map(dongNguoiDung))));
}

function dongNguoiDung(n) {
  const la_toi = n.id === toi.id;
  return el("tr", {},
    el("td", { lop: "dong-ten" }, el("b", {}, n.ho_ten + (la_toi ? " (bạn)" : "")),
      el("span", { lop: "phu nho" }, n.ten_dang_nhap || n.email || "")),
    el("td", {}, el("span", { lop: "nhan-mau " + (n.vai_tro === "quan_ly" ? "ql" : "xam") }, n.ten_vai_tro)),
    el("td", { lop: "so" }, so(n.so_vuon)),
    el("td", { lop: "so" }, so(n.so_lan_do)),
    el("td", {}, n.dang_hoat_dong ? el("span", { lop: "nhan-mau dat" }, "Đang hoạt động")
      : el("span", { lop: "nhan-mau day" }, "Đã khoá")),
    el("td", {}, ngay(n.ngay_tao)),
    el("td", {}, el("div", { lop: "thao-tac" },
      el("button", { lop: "nut nho-nut", type: "button", onclick: () => suaNguoiDung(n) }, "Sửa"),
      el("button", { lop: "nut nho-nut", type: "button", disabled: la_toi, onclick: () => khoaNguoiDung(n) },
        n.dang_hoat_dong ? "Khoá" : "Mở khoá"),
      el("button", { lop: "nut nho-nut nguy", type: "button", disabled: la_toi,
        title: n.so_lan_do ? "Đã có lần đo, nên khoá thay vì xoá" : null, onclick: () => xoaNguoiDung(n) }, "Xoá"))));
}

function suaNguoiDung(n) {
  const moi = !n;
  hopThoai(moi ? "Thêm tài khoản" : `Sửa tài khoản ${n.ho_ten}`, [
    moi ? oNhap("Tên đăng nhập", "ten_dang_nhap", "", { required: true, autocomplete: "off" }) : null,
    oNhap("Họ tên", "ho_ten", n ? n.ho_ten : "", { required: true }),
    el("label", {}, "Vai trò", el("select", { name: "vai_tro", disabled: n && n.id === toi.id,
      title: n && n.id === toi.id ? "Không tự đổi vai trò của chính mình" : null },
      el("option", { value: "nguoi_dung", selected: !n || n.vai_tro === "nguoi_dung" }, "Người dùng"),
      el("option", { value: "quan_ly", selected: n && n.vai_tro === "quan_ly" }, "Quản lý"))),
    oNhap(moi ? "Mật khẩu (ít nhất 6 ký tự)" : "Đặt lại mật khẩu (để trống nếu không đổi)", "mat_khau", "",
      { type: "password", autocomplete: "new-password", required: moi }),
  ], moi ? "Thêm" : "Lưu", async (f) => {
    const du_lieu = { ho_ten: f.ho_ten.value.trim(), vai_tro: f.vai_tro.value };
    if (moi) await api("POST", "/nguoi-dung", { ...du_lieu, ten_dang_nhap: f.ten_dang_nhap.value.trim(), mat_khau: f.mat_khau.value });
    else await api("PUT", `/nguoi-dung/${n.id}`, { ...du_lieu, mat_khau: f.mat_khau.value || null });
    bao(moi ? "Đã thêm tài khoản" : "Đã lưu thay đổi");
  });
}

function khoaNguoiDung(n) {
  const khoa = Boolean(n.dang_hoat_dong);
  xacNhan(khoa ? `Khoá tài khoản ${n.ho_ten}?` : `Mở khoá tài khoản ${n.ho_ten}?`,
    khoa ? "Người này sẽ bị đăng xuất và không đăng nhập được nữa cho tới khi mở khoá." : "Người này sẽ đăng nhập lại được.",
    khoa ? "Khoá" : "Mở khoá", async () => {
      await api("PUT", `/nguoi-dung/${n.id}`, { dang_hoat_dong: !khoa });
      bao(khoa ? "Đã khoá tài khoản" : "Đã mở khoá tài khoản");
    }, khoa);
}

function xoaNguoiDung(n) {
  xacNhan(`Xoá tài khoản ${n.ho_ten}?`, "Không hoàn tác được. Người đã có lần đo thì nên khoá thay vì xoá.",
    "Xoá", async () => {
      await api("DELETE", `/nguoi-dung/${n.id}`);
      bao("Đã xoá tài khoản");
    }, true);
}

// ---------------------------------------------------------------- loai cay

async function veLoaiCay() {
  const ds = await api("GET", "/loai-rau");
  return [
    dauTrang("Loại cây và ngưỡng mật độ", "App so mật độ đo được với khoảng này để báo thưa, vừa hay dày",
      el("button", { lop: "nut chinh", type: "button", onclick: () => suaLoaiCay() }, "Thêm loại cây")),
    !ds.length ? el("div", { lop: "bang-bao" }, el("p", { lop: "trong" }, "Chưa có loại cây nào."))
      : el("div", { lop: "bang-bao" }, el("table", {},
        el("thead", {}, el("tr", {}, el("th", {}, "Loại cây"), el("th", { lop: "so" }, "Mật độ hợp lý"),
          el("th", { lop: "so" }, "Khu vực đang trồng"), el("th", {}, "Ghi chú"), el("th", { lop: "so" }, "Thao tác"))),
        el("tbody", {}, ds.map((l) => el("tr", {},
          el("td", { lop: "dong-ten" }, el("b", {}, l.ten), el("span", { lop: "phu nho" }, l.ma)),
          el("td", { lop: "so" }, `${so(l.mat_do_min, 1)} – ${so(l.mat_do_max, 1)} cây/m²`),
          el("td", { lop: "so" }, so(l.so_khu_vuc)),
          el("td", {}, l.ghi_chu || "—"),
          el("td", {}, el("div", { lop: "thao-tac" },
            el("button", { lop: "nut nho-nut", type: "button", onclick: () => suaLoaiCay(l) }, "Sửa"),
            el("button", { lop: "nut nho-nut nguy", type: "button", disabled: l.so_khu_vuc > 0,
              title: l.so_khu_vuc > 0 ? "Còn khu vực đang trồng loại này" : null, onclick: () => xoaLoaiCay(l) }, "Xoá")))))))),
  ];
}

function suaLoaiCay(l) {
  hopThoai(l ? `Sửa ${l.ten}` : "Thêm loại cây", [
    oNhap("Tên loại cây", "ten", l ? l.ten : "", { required: true, maxlength: 50 }),
    el("div", { lop: "hai-o" },
      oNhap("Thấp nhất (cây/m²)", "min", l ? l.mat_do_min : "", { type: "number", step: "0.1", min: "0.1", required: true }),
      oNhap("Cao nhất (cây/m²)", "max", l ? l.mat_do_max : "", { type: "number", step: "0.1", min: "0.1", max: "400", required: true })),
    oNhap("Ghi chú", "ghi_chu", l ? l.ghi_chu || "" : ""),
  ], l ? "Lưu" : "Thêm", async (f) => {
    const du_lieu = { ten: f.ten.value.trim(), mat_do_min: Number(f.min.value),
      mat_do_max: Number(f.max.value), ghi_chu: f.ghi_chu.value.trim() };
    if (l) await api("PUT", `/loai-rau/${encodeURIComponent(l.ma)}`, du_lieu);
    else await api("POST", "/loai-rau", du_lieu);
    bao(l ? "Đã lưu loại cây" : "Đã thêm loại cây");
  });
}

function xoaLoaiCay(l) {
  xacNhan(`Xoá loại cây ${l.ten}?`, "Không hoàn tác được.", "Xoá", async () => {
    await api("DELETE", `/loai-rau/${encodeURIComponent(l.ma)}`);
    bao("Đã xoá loại cây");
  }, true);
}

// ---------------------------------------------------------------- hop thoai

function oNhap(nhan, ten, gia_tri, them = {}) {
  return el("label", {}, nhan, el("input", { name: ten, value: gia_tri, ...them }));
}

// Mo hop thoai co form; luu xong thi dong va ve lai trang hien tai.
function hopThoai(tieu_de, o, chu_nut, khi_luu, nguy = false) {
  const hop = document.getElementById("hop-thoai");
  const loi = el("p", { lop: "loi", role: "alert" });
  const nut = el("button", { lop: "nut " + (nguy ? "nguy-day" : "chinh"), type: "submit" }, chu_nut);
  const form = el("form", { novalidate: true, onsubmit: async (e) => {
    e.preventDefault();
    if (!form.checkValidity()) { loi.textContent = "Điền đủ các ô bắt buộc cho đúng."; return; }
    nut.disabled = true;
    try {
      await khi_luu(form);
      hop.close();
      moTrang();
    } catch (err) {
      loi.textContent = err.message;
    } finally {
      nut.disabled = false;
    }
  } },
  el("h3", {}, tieu_de), o, loi,
  el("div", { lop: "hang-nut" },
    el("button", { lop: "nut", type: "button", onclick: () => hop.close() }, "Huỷ"), nut));
  hop.replaceChildren(form);
  hop.showModal();
}

function xacNhan(tieu_de, mo_ta, chu_nut, khi_dong_y, nguy) {
  hopThoai(tieu_de, [el("p", { lop: "phu" }, mo_ta)], chu_nut, khi_dong_y, nguy);
}

// ---------------------------------------------------------------- khoi dong

document.getElementById("form-dang-nhap").addEventListener("submit", dangNhap);
document.getElementById("nut-dang-xuat").addEventListener("click", thoat);
window.addEventListener("hashchange", moTrang);

if (token) {
  api("GET", "/toi")
    .then((nd) => (nd.vai_tro === "quan_ly" ? vaoTrang(nd) : thoat()))
    .catch(() => thoat());
}
