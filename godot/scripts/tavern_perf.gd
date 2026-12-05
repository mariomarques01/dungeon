extends RefCounted
## Ten seconds of process-frame intervals, bounded even at high refresh rates.
const CAPACITY = 4096
const WINDOW_USEC = 10_000_000
var intervals := PackedInt64Array()
var sorted := PackedInt64Array()
var cursor := 0
var count := 0
var previous := 0
var next_report := 0
var overlay_usec := 0
var overlay_calls := 0
var base_usec := 0
var base_calls := 0
var text_usec := 0
var text_calls := 0

func _init() -> void:
 intervals.resize(CAPACITY)

func attach() -> void:
 JavaScriptBridge.eval("""
 (() => {
   const panel = document.createElement('aside');
   panel.id = 'dungeon-perf';
   panel.style.cssText = 'position:fixed;z-index:9999;top:max(4px,env(safe-area-inset-top));left:max(4px,env(safe-area-inset-left));max-width:95vw;background:#17121bee;color:#fff;padding:6px;font:11px monospace;touch-action:auto';
   const report = document.createElement('pre');
   report.style.margin = '0 0 4px';
   const button = document.createElement('button');
   button.textContent = 'Copiar relatório';
   const fallback = document.createElement('textarea');
   fallback.hidden = true;
   fallback.readOnly = true;
   fallback.rows = 7;
   fallback.style.cssText = 'display:block;max-width:90vw;touch-action:auto;user-select:text;-webkit-user-select:text';
   fallback.style.display = 'none';
   button.onclick = async () => {
     try {
       await navigator.clipboard.writeText(report.textContent);
       button.textContent = 'Copiado';
       setTimeout(() => button.textContent = 'Copiar relatório', 1200);
     } catch (_) {
       fallback.value = report.textContent;
       fallback.hidden = false;
       fallback.style.display = 'block';
       fallback.focus();
       fallback.select();
       fallback.setSelectionRange(0, fallback.value.length);
     }
   };
   panel.append(report, button, fallback);
   document.body.append(panel);
 })();
 """)

func sample(now: int) -> void:
 if previous != 0:
  intervals[cursor] = now - previous
  cursor = (cursor + 1) % CAPACITY
  count = mini(count + 1, CAPACITY)
 previous = now

func metrics() -> Vector3:
 var elapsed := 0
 var used := 0
 while used < count and elapsed < WINDOW_USEC:
  used += 1
  elapsed += intervals[posmod(cursor - used, CAPACITY)]
 if used == 0 or elapsed == 0:
  return Vector3.ZERO
 sorted.resize(used)
 var window := 0
 var left := 0
 var worst := INF
 for i in range(used):
  var duration := intervals[posmod(cursor - used + i, CAPACITY)]
  sorted[i] = duration
  window += duration
  while left < i and window - intervals[posmod(cursor - used + left, CAPACITY)] >= 1_000_000:
   window -= intervals[posmod(cursor - used + left, CAPACITY)]
   left += 1
  if window >= 1_000_000:
   worst = minf(worst, (i - left + 1) * 1_000_000.0 / window)
 sorted.sort()
 return Vector3(used * 1_000_000.0 / elapsed, sorted[ceili(used * 0.95) - 1] / 1000.0, worst if is_finite(worst) else -1.0)

func tick() -> void:
 var now := Time.get_ticks_usec()
 sample(now)
 if now < next_report:
  return
 next_report = now + 1_000_000
 var data := metrics()
 var worst := '—' if data.z < 0 or count == 0 else '%.1f FPS' % data.z
 var report := 'FPS médio %.1f | p95 %.2f ms\nPior 1 s %s\nCPU médio por chamada (último intervalo)\npaint_overlay %.3f ms\npaint_base %.3f ms\ntext() %.3f ms' % [
  data.x, data.y, worst, overlay_usec / (1000.0 * maxi(1, overlay_calls)),
  base_usec / (1000.0 * maxi(1, base_calls)), text_usec / (1000.0 * maxi(1, text_calls))]
 JavaScriptBridge.eval("document.querySelector('#dungeon-perf pre').textContent=" + JSON.stringify(report))
 overlay_usec = 0
 overlay_calls = 0
 base_usec = 0
 base_calls = 0
 text_usec = 0
 text_calls = 0
