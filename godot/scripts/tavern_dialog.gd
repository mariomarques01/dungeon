extends CanvasLayer
# One modal for text and forms: an HTML dialog on the web, where the phone keyboard and the
# clipboard work, and Godot controls on the other platforms.
# view: {'title','text','status','long' (read only text),'input' ({'label','type'} or absent),'buttons' ([[id,label],...])}
signal chosen(id: String,value: String)
signal closed

var shown=false
var web_callback
var box: PanelContainer
var field: LineEdit
var status_label: Label

func _init() -> void:
 layer=50

func open(view: Dictionary) -> void:
 shown=true
 if OS.has_feature('web'):open_web(view)
 else:open_native(view)

func close() -> void:
 if not shown:return
 shown=false
 if OS.has_feature('web'):JavaScriptBridge.eval("document.getElementById('dungeon-dialog')?.remove()")
 else:
  Input.emulate_mouse_from_touch=false
  for child in get_children():child.queue_free()
 closed.emit()

func set_status(message: String) -> void:
 if not shown:return
 if OS.has_feature('web'):JavaScriptBridge.eval("{const s=document.querySelector('#dungeon-dialog [role=status]');if(s)s.textContent=%s}"%JSON.stringify(message))
 elif status_label:status_label.text=message

func pressed(id: String,value: String) -> void:
 if not shown:return
 if id=='close':close()
 else:chosen.emit(id,value)

func open_web(view: Dictionary) -> void:
 if web_callback==null:web_callback=JavaScriptBridge.create_callback(func(args):pressed(str(args[0]),str(args[1])))
 JavaScriptBridge.get_interface('window').dungeonDialog=web_callback
 # Every value enters through textContent, never as markup.
 JavaScriptBridge.eval("""
 (view => {
   document.getElementById('dungeon-dialog')?.remove();
   const dialog=document.createElement('dialog');
   dialog.id='dungeon-dialog';
   dialog.style.cssText='width:min(92vw,520px);box-sizing:border-box;max-height:88vh;overflow:auto;background:#241722;color:#fff4db;border:2px solid #e0b45c;border-radius:16px;padding:20px;font:17px/1.45 system-ui;touch-action:auto;user-select:text;-webkit-user-select:text';
   const add=(tag,text,css)=>{const e=document.createElement(tag);e.textContent=text||'';e.style.cssText=css||'';dialog.append(e);return e;};
   add('h2',view.title,'margin:0 0 8px;color:#ffd77a;font-size:23px');
   if(view.text)add('p',view.text,'margin:0 0 12px;white-space:pre-line');
   if(view.long){const t=add('textarea','','box-sizing:border-box;width:100%;height:52vh;font:14px/1.4 ui-monospace,monospace;background:#140d18;color:#fff4db;border:1px solid #6b4a22;border-radius:8px;padding:8px;touch-action:auto');t.readOnly=true;t.value=view.long;t.setAttribute('aria-label',view.title);}
   let field=null;
   if(view.input){
     const label=add('label',view.input.label,'display:block;margin-bottom:4px');
     field=add('input','','box-sizing:border-box;width:100%;min-height:48px;font-size:18px;padding:8px 12px;border-radius:8px;border:1px solid #bb9453;background:#140d18;color:#fff4db;touch-action:auto');
     field.id='dungeon-dialog-field';label.htmlFor=field.id;
     if(view.input.type==='email'){field.type='email';field.autocomplete='email';}
     else{field.type='text';field.inputMode='numeric';field.autocomplete='one-time-code';}
   }
   const send=id=>window.dungeonDialog(id,field?field.value:'');
   const status=add('p',view.status,'margin:10px 0;min-height:1.4em;color:#ffe0a0');status.setAttribute('role','status');
   for(const [id,label] of view.buttons){
     const b=add('button',label,'display:block;width:100%;min-height:48px;margin-top:8px;font:600 17px system-ui;border-radius:10px;border:2px solid #e0c185;cursor:pointer;'+(id==='close'?'background:#382a25;color:#fff4db':'background:#c9a362;color:#35251b'));
     b.dataset.id=id;b.onclick=()=>send(id);
   }
   if(field)field.onkeydown=e=>{e.stopPropagation();if(e.key==='Enter'){e.preventDefault();send(view.buttons[0][0]);}};
   dialog.addEventListener('cancel',e=>{e.preventDefault();send('close');});
   document.body.append(dialog);dialog.showModal();
 })(VIEW_JSON);
 """.replace('VIEW_JSON',JSON.stringify(view)))

func open_native(view: Dictionary) -> void:
 for child in get_children():child.queue_free()
 # The game reads the touches by itself; the controls need the emulated mouse.
 Input.emulate_mouse_from_touch=true
 var screen: Vector2=get_viewport().get_visible_rect().size
 var unit=clampf(minf(screen.x,screen.y)/500.0,0.8,3.0)
 var shade=ColorRect.new()
 shade.color=Color(0.01,0.02,0.04,0.78);shade.set_anchors_preset(Control.PRESET_FULL_RECT)
 add_child(shade)
 box=PanelContainer.new()
 var look=StyleBoxFlat.new()
 look.bg_color=Color('241722');look.border_color=Color('e0b45c');look.set_border_width_all(2);look.set_corner_radius_all(16);look.set_content_margin_all(20*unit)
 box.add_theme_stylebox_override('panel',look)
 var column=VBoxContainer.new()
 column.add_theme_constant_override('separation',int(10*unit))
 box.add_child(column)
 var wide=minf(screen.x*0.92,560*unit)
 box.custom_minimum_size.x=wide
 var write=func(value: String,size: float,color: Color) -> Label:
  var label=Label.new()
  label.text=value;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  label.add_theme_font_size_override('font_size',int(size*unit));label.add_theme_color_override('font_color',color)
  column.add_child(label)
  return label
 write.call(view.title,24,Color('ffd77a'))
 if view.has('text'):write.call(view.text,17,Color('fff4db'))
 if view.has('long'):
  var area=TextEdit.new()
  area.text=view.long;area.editable=false;area.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
  area.custom_minimum_size.y=screen.y*0.5
  area.add_theme_font_size_override('font_size',int(14*unit))
  column.add_child(area)
 field=null
 if view.has('input'):
  write.call(view.input.label,17,Color('fff4db'))
  field=LineEdit.new()
  field.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS if view.input.type=='email' else LineEdit.KEYBOARD_TYPE_NUMBER
  field.add_theme_font_size_override('font_size',int(19*unit));field.custom_minimum_size.y=48*unit
  field.text_submitted.connect(func(value):pressed(view.buttons[0][0],value))
  column.add_child(field)
 status_label=write.call(str(view.get('status','')),16,Color('ffe0a0'))
 for item in view.buttons:
  var button=Button.new()
  button.text=item[1];button.custom_minimum_size.y=48*unit
  button.add_theme_font_size_override('font_size',int(18*unit))
  var main: bool=item[0]!='close'
  for state in ['normal','hover','pressed','focus']:
   var face=StyleBoxFlat.new()
   face.bg_color=Color('c9a362') if main else Color('382a25')
   if state=='hover':face.bg_color=face.bg_color.lightened(0.10)
   if state=='pressed':face.bg_color=face.bg_color.darkened(0.15)
   if state=='focus':face.draw_center=false
   face.border_color=Color('fff4db') if state=='focus' else Color('e0c185');face.set_border_width_all(2);face.set_corner_radius_all(int(10*unit))
   button.add_theme_stylebox_override(state,face)
  for state in ['font_color','font_hover_color','font_pressed_color','font_focus_color']:button.add_theme_color_override(state,Color('35251b') if main else Color('fff4db'))
  button.pressed.connect(func():pressed(item[0],field.text if field else ''))
  column.add_child(button)
 add_child(box)
 await get_tree().process_frame
 if not is_instance_valid(box) or not box.is_inside_tree():return
 box.reset_size()
 box.position=(screen-box.size)/2
 # The keyboard covers the lower half of a phone.
 if field:
  box.position.y=minf(box.position.y,screen.y*0.06)
  field.grab_focus()
