// Construye la comparación carácter por carácter en los mockups (la versión React está en components/AddressCompare.tsx).
document.querySelectorAll('[data-compare]').forEach(function (el) {
  var reg = el.dataset.reg, req = el.dataset.req, size = 4, diffs = 0;
  function groups(str, other, mark) {
    var body = str.slice(2), oth = other.slice(2), out = '';
    for (var i = 0; i < body.length; i += size) {
      var g = '', gd = false;
      for (var j = i; j < Math.min(i + size, body.length); j++) {
        var d = body[j].toLowerCase() !== (oth[j] || '').toLowerCase();
        if (d && mark) { gd = true; diffs++; }
        g += '<span class="bp-compare__char' + (d && mark ? ' bp-compare__char--diff' : '') + '">' + body[j] + '</span>';
      }
      var cls = mark ? (gd ? ' bp-compare__group--diff' : (el.dataset.state === 'validated' ? ' bp-compare__group--match' : '')) : (el.dataset.state === 'validated' ? ' bp-compare__group--match' : '');
      out += '<span class="bp-compare__group' + cls + '">' + (i === 0 ? '<span class="bp-compare__char bp-muted">0x</span>' : '') + g + '</span>';
    }
    return out;
  }
  var a = groups(reg, req, false), b = groups(req, reg, true);
  el.querySelector('[data-row="reg"]').innerHTML = a;
  el.querySelector('[data-row="req"]').innerHTML = b;
  var n = el.querySelector('[data-diffs]'); if (n) n.textContent = diffs;
});
