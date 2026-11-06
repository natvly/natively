base='/tmp/natively-menu-rapid-20261104'
app='/tmp/natively-menu-geometry-20261104/application/natively_sdk/native/ios/Sources/NativelyIos/'
s=File.read(base+'/traced-before-trial.swift.txt')
s=s.sub('var menuEnded:', 'var menuEnding: ((UIContextMenuConfiguration) -> Void)?\n    var menuEnded:'.gsub('\\n',"\n"))
s=s.sub('let ended = menuEnded', 'menuEnding?(configuration); let ended = menuEnded')
File.write(app+'NativelyMeasurementHost.swift',s)
p=app+'NativelyIosHost.swift'
s=File.read(p)
File.write(base+'/traced-before-retained-host.swift.txt',s)
s=s.sub('        button?.menuEnded =', '        button?.menuEnding = { [weak self] configuration in\n            guard let presentation = self?.menuPresentations[id], presentation.buttonConfiguration === configuration else { return }\n            presentation.closing = true\n        }\n        button?.menuEnded ='.gsub('\\n',"\n"))
s=s.sub('presentation.buttonConfiguration = configuration', 'presentation.buttonConfiguration = configuration\n            presentation.closing = false'.gsub('\\n',"\n"))
s=s.sub('        guard menuPresentations.isEmpty, descriptor.canOpen,', '        let previous = menuPresentations[id]\n        let continuing = previous?.owner == owner && previous?.closing == true && previous?.buttonConfiguration != nil && menuPresentations.count == 1\n        guard (menuPresentations.isEmpty || continuing), descriptor.canOpen,'.gsub('\\n',"\n"))
s=s.sub('let presentation = NativelyMenuPresentation(id: id, item: item, source: source, button: button, descriptor: descriptor)', 'let presentation = continuing ? previous! : NativelyMenuPresentation(id: id, item: item, source: source, button: button, descriptor: descriptor)')
File.write(p,s)
