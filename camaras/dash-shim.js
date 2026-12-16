/* Adaptador: ejecuta el dash de cámaras (hecho para el entorno de artefactos) dentro del portal.
   Los datos salen de la función cam_datos de Supabase, que valida el acceso por correo (portal_puede('camaras')). */
(function () {
  "use strict";
  var DEF = {coord:"",det:false,ed1:"2026-01-01",ed2:"2026-01-01",edw:"",enom:"",ent:"",entu:"",euni:"",grupo:"OPERADORES",jefe:"",minh:10,planta:"",q:"",sd:"",selc:"",selo:"",selu:"",sh:"",side:true,tab:"cli",uni:"",xc:""};
  var IDS = ["desconect","fuera","fuera_tot","corte","pesos","op_sem","tipo_sem","anexo_uni","calidad","sin_match","uni_sem","cat_tipos","op_tipo","uni_tipo"];
  var DEP = {ev_op: function (p) { return {enom: p.enom, ed1: p.ed1, ed2: p.ed2}; }, ev_uni: function (p) { return {euni: p.euni, ed1: p.ed1, ed2: p.ed2}; }};
  var P = Object.assign({}, DEF), S = {}, drawers = {}, onData = [], last = {}, token = {}, timer = 0, started = false, denied = false;
  var h = (location.hash || "").replace("#", ""); if (/^[a-z]{2,4}$/.test(h)) P.tab = h;

  function load(id, args) {
    var t = token[id] = (token[id] || 0) + 1;
    S[id] = {status: "loading", data: []}; schedule();
    function go(n) {
      return (id === "desconect" ? LIPU.sb().rpc("cam_desconect") : LIPU.sb().rpc("cam_datos", {p_id: id, p_args: args || {}})).then(function (r) {
        if (t !== token[id]) return;
        if (r.error) {
          if (r.error.code === "42501" || /sin_acceso/.test(r.error.message || "")) { denied = true; showMsg("Tu usuario no tiene acceso a este reporte. Pide al administrador que te lo asigne."); }
          if (n < 1 && !denied) return go(n + 1);
          S[id] = {status: "error", data: [], error: r.error.message}; schedule(); return;
        }
        S[id] = {status: "ok", data: Array.isArray(r.data) ? r.data : []}; schedule();
      }, function () { if (t !== token[id]) return; if (n < 1) return go(n + 1); S[id] = {status: "error", data: []}; schedule(); });
    }
    go(0);
  }
  function showMsg(m) { var e = document.getElementById("sinSesion"); if (e) { e.querySelector("p").textContent = m; e.hidden = false; } var r = document.getElementById("cam_root"); if (r) r.hidden = true; }
  function depLoad(force) {
    Object.keys(DEP).forEach(function (id) {
      var a = DEP[id](P), k = JSON.stringify(a);
      if (!force && last[id] === k) return; last[id] = k;
      var main = a.enom || a.euni;
      if (!main) { token[id] = (token[id] || 0) + 1; S[id] = {status: "ok", data: []}; schedule(); return; }
      load(id, a);
    });
  }
  function drawAll() {
    timer = 0; if (!started) return;
    onData.forEach(function (f) { try { f(); } catch (e) { console.error(e); } });
    Object.keys(drawers).forEach(drawOne);
  }
  function drawOne(id) {
    var f = drawers[id]; if (!f) return;
    document.querySelectorAll('[data-draw="' + id + '"]').forEach(function (el) {
      if (el.closest("[hidden]")) return;
      try { f(el); } catch (e) { console.error("draw " + id, e); }
    });
  }
  function schedule() { if (!timer) timer = setTimeout(drawAll, 30); }

  window.dash = {
    colors: ["#066a38", "#2563eb", "#ea580c", "#8b5cf6", "#0891b2", "#b42318"],
    data: function (id) { return S[id] || {status: "loading", data: []}; },
    draw: function (id, fn) { if (typeof fn === "function") { drawers[id] = fn; schedule(); } else drawOne(id); },
    params: function () { return P; },
    setParams: function (o) { Object.assign(P, o); depLoad(false); schedule(); },
    resetParams: function () { P = Object.assign({}, DEF); depLoad(false); schedule(); },
    onData: function (f) { onData.push(f); },
    refresh: function (id) { if (DEP[id]) { depLoad(true); } else if (IDS.indexOf(id) >= 0) load(id, {}); },
    setLink: function (v) { try { history.replaceState(null, "", "#" + v); } catch (e) {} },
    start: function () { started = true; IDS.forEach(function (id) { load(id, {}); }); depLoad(true); schedule(); }
  };
})();
