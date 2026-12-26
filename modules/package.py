import plistlib as pl,sys,shutil
from pathlib import Path
m=sys.argv[1]
stage=Path(sys.argv[2])
side=m=='OSESide'
name='OS Experience6 · '+('Панель' if side else 'Баннеры')
desc='Теперь в Центре уведомлений можно менять яркость и громкость, управлять музыкой и блокировать поворот экрана.' if side else 'Компактные баннеры уведомлений в углу экрана.'
prefix='io.github.badrob0t.'+m.lower()
def write(path,value):
    f=stage/path
    f.parent.mkdir(parents=True,exist_ok=True)
    f.write_bytes(pl.dumps(value))
write('Library/MobileSubstrate/DynamicLibraries/'+m+'.plist',dict(Filter=dict(Bundles=['com.apple.springboard'])))
controller=m+'Controller'
bundle='Library/PreferenceBundles/'+m+'.bundle/'
info=pl.loads(Path('../prefs/Info.plist').read_bytes())
info.update(CFBundleExecutable=m,CFBundleIdentifier=prefix+'.prefs',NSPrincipalClass=controller,CFBundleVersion='0.1.0',CFBundleShortVersionString='0.1.0')
write(bundle+'Info.plist',info)
loader='Library/PreferenceLoader/Preferences/'
write(loader+m+'.plist',dict(entry=dict(cell='PSLinkCell',bundle=m,detail=controller,isController=True,label=name,icon=m+'.png')))
for suffix in ['.png','@2x.png']:
    for d in [loader,bundle]:
        shutil.copy('../prefs/OSExperience'+suffix,stage/(d+m+suffix))
text=('Проведите двумя пальцами от правого края к центру.' if side else 'Штатные баннеры приложений будут появляться справа.')+' После изменения настроек перезапустите интерфейс.'
items=[dict(cell='PSGroupCell',label=name,footerText=text)]
for key,label in [('Enabled','Включить'),('Left','Слева')]+([('Single','Одним пальцем'),('Wide','Расширить зону жеста'),('HideControls','Скрыть пульт управления')] if side else []):
    items.append(dict(cell='PSSwitchCell',key=key,label=label,get='read:',set='write:forSpecifier:'))
items.append(dict(cell='PSButtonCell',label='Проверить панель' if side else 'Проверить баннер',action='preview:'))
items.extend([dict(cell='PSGroupCell',footerText='При установленном '+('MountainCenter' if side else 'Emblem')+' модуль пропускает запуск. После сбоя при старте выключите и включите модуль для повторной попытки.'),dict(cell='PSButtonCell',label='Перезапустить интерфейс',action='restart:')])
write(bundle+m+'.plist',dict(title=name,items=items))
(stage/'DEBIAN').mkdir()
(stage/'DEBIAN/control').write_text(f'''Package: {prefix}
Name: {name}
Version: {'0.1.0' if side else '0.1.0~test3'}
Architecture: iphoneos-arm
Maintainer: badrob0t
Depends: mobilesubstrate, preferenceloader, firmware (>= 6.1), firmware (<< 6.2), io.github.badrob0t.osexperience6 (>= 1.0.7-3~perf2)
Description: {desc}
Section: Tweaks
''')
