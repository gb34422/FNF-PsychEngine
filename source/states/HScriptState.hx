package;

import flixel.FlxG;
import flixel.FlxState;
import psychlua.HScript; // Ou o caminho do interpretador de HScript do seu Psych 1.0.4

class HScriptState extends MusicBeatState
{
    var scriptPath:String;
    var hscript:HScript;

    public function new(path:String)
    {
        super();
        scriptPath = path;
    }

    override function create()
    {
        super.create();
        
        // Inicializa o Hscript para ler arquivos externos dinamicamente na pasta de mods
        try {
            hscript = new HScript(null, scriptPath);
            if (hscript != null) {
                hscript.set('add', add);
                hscript.set('remove', remove);
                hscript.set('FlxG', FlxG);
                hscript.set('Paths', Paths);
                
                if (hscript.exists('create'))
                    hscript.call('create', []);
            }
        } catch(e:Dynamic) {
            trace('Erro ao carregar HScript externo: ' + e);
        }
    }

    override function update(elapsed:Float)
    {
        super.update(elapsed);
        if (hscript != null && hscript.exists('update')) {
            hscript.call('update', [elapsed]);
        }
    }
}
