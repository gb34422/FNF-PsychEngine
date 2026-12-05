package;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;

class CodenameMenuState extends MusicBeatState
{
    override function create()
    {
        super.create();
        
        // Exemplo de inicialização compatível com o Psych 1.0.4
        FlxG.mouse.visible = true;
        
        var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('seu-fundo-aqui'));
        bg.antialiasing = ClientPrefs.data.antialiasing; // Nota: No Psych 1.0.4, as preferências usam 'ClientPrefs.data'
        add(bg);
    }

    override function update(elapsed:Float)
    {
        super.update(elapsed);

        if (controls.BACK)
        {
            MusicBeatState.switchState(new MainMenuState());
        }
    }
}
