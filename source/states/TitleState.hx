package states;

import backend.WeekData;

import flixel.input.keyboard.FlxKey;
import flixel.input.gamepad.FlxGamepad;
import flixel.group.FlxGroup;
import openfl.Assets;
import openfl.display.BlendMode;

import states.StoryMenuState;
import states.MainMenuState;

/**
 * Nico's Funkbots - tela de título.
 * Estrutura do TitleState original do Psych Engine 1.0.4 (create, startIntro, update,
 * entrada por teclado/gamepad/toque, statics usados pelo Main), com a cena do NicoTitle.hx
 * (Codename Engine) revelada depois da intro de textos (vcr.ttf): estacionamento, camadas do teto, silhueta, feixes de luz piscando,
 * personagens e logo dançando.
 *
 * Imagens em images/title/:
 *   0.png                       fundo (estacionamento)
 *   1.png ... 8b.png            camadas do teto (1 = mais perto, 8b = mais longe)
 *   199966.png                  silhueta com olhos brilhando
 *   IMG_8571.png / IMG_8578.png feixes de luz (piscam)
 *   IMG_8573.png                BF e GF
 *   logo.png                    logo Nico's Funkbots (já recortada)
 */
class TitleState extends MusicBeatState
{
	public static var muteKeys:Array<FlxKey> = [FlxKey.ZERO];
	public static var volumeDownKeys:Array<FlxKey> = [FlxKey.NUMPADMINUS, FlxKey.MINUS];
	public static var volumeUpKeys:Array<FlxKey> = [FlxKey.NUMPADPLUS, FlxKey.PLUS];

	public static var initialized:Bool = false;
	public static var closedState:Bool = false;

	// ---- intro com textos (vcr.ttf) ----
	static final INTRO_FONT_SIZE:Int = 48;

	var credGroup:FlxGroup = new FlxGroup();
	var textGroup:FlxGroup = new FlxGroup();
	var blackScreen:FlxSprite;
	var ngSpr:FlxSprite;
	var curWacky:Array<String> = [];

	// ---- config da logo (ajuste aqui) ----
	static final LOGO_WIDTH:Float = 360; // largura na tela
	static final LOGO_Y:Float = 15;      // posição vertical base (distância do topo)

	// ---- cena ----
	var head:FlxSprite;
	var light1:FlxSprite;
	var light2:FlxSprite;
	var chars:FlxSprite;
	var darkOverlay:FlxSprite;
	var logo:FlxSprite;
	var logoGlow:FlxSprite;

	var logoBaseX:Float = 0;
	var logoBaseScale:Float = 1;
	var titleTime:Float = 0;

	// ---- estado do pisca (lâmpada fluorescente defeituosa) ----
	var lightLevel:Float = 1;   // intensidade atual da luz 1
	var lightLevel2:Float = 1;  // luz 2 (segue um pouco atrasada, parece independente)
	var lightTarget:Float = 1;
	var flickState:String = "steady"; // steady | burst | off
	var flickTimer:Float = 2;
	var burstLeft:Int = 0;
	var comingBack:Bool = false;

	override public function create():Void
	{
		Paths.clearStoredMemory();
		super.create();
		Paths.clearUnusedMemory();

		if(!initialized)
		{
			ClientPrefs.loadPrefs();
			Language.reloadPhrases();
		}

		curWacky = FlxG.random.getObject(getIntroTextShit());

		if(!initialized)
		{
			if(FlxG.save.data != null && FlxG.save.data.fullscreen)
			{
				FlxG.fullscreen = FlxG.save.data.fullscreen;
				//trace('LOADED FULLSCREEN SETTING!!');
			}
			persistentUpdate = true;
			persistentDraw = true;
		}

		if (FlxG.save.data.weekCompleted != null)
		{
			StoryMenuState.weekCompleted = FlxG.save.data.weekCompleted;
		}

		FlxG.mouse.visible = false;
		#if FREEPLAY
		MusicBeatState.switchState(new FreeplayState());
		#elseif CHARTING
		MusicBeatState.switchState(new ChartingState());
		#else
		if(FlxG.save.data.flashing == null && !FlashingState.leftState)
		{
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
			MusicBeatState.switchState(new FlashingState());
		}
		else
			startIntro();
		#end
	}

	function startIntro()
	{
		persistentUpdate = true;
		FlxG.camera.bgColor = 0xFF000000;

		if (!initialized && FlxG.sound.music == null)
			FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);

		Conductor.bpm = 102; // bpm do freakyMenu

		// a cena do Nico fica por baixo da tela preta dos créditos
		buildScene();

		blackScreen = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		blackScreen.scale.set(FlxG.width, FlxG.height);
		blackScreen.updateHitbox();
		credGroup.add(blackScreen);

		ngSpr = new FlxSprite(0, FlxG.height * 0.52).loadGraphic(Paths.image('newgrounds_logo'));
		ngSpr.visible = false;
		ngSpr.setGraphicSize(Std.int(ngSpr.width * 0.8));
		ngSpr.updateHitbox();
		ngSpr.screenCenter(X);
		ngSpr.antialiasing = ClientPrefs.data.antialiasing;

		add(credGroup);
		add(ngSpr);

		if (initialized)
			skipIntro();
		else
			initialized = true;
	}

	// ---------------- CENA ----------------
	function imgOk(key:String):Bool
		return Paths.fileExists('images/' + key + '.png', IMAGE);

	function makeLayer(name:String):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite(0, 0);
		var key:String = 'title/' + name;
		if (imgOk(key))
		{
			spr.loadGraphic(Paths.image(key));
			spr.setGraphicSize(FlxG.width); // cobre a largura da tela
			spr.updateHitbox();
			spr.screenCenter();
			spr.antialiasing = ClientPrefs.data.antialiasing;
		}
		else
		{
			trace('Title: images/' + key + '.png nao encontrado');
			spr.makeGraphic(8, 8, 0x00000000);
			spr.visible = false;
		}
		add(spr);
		return spr;
	}

	function makeLogo():FlxSprite
	{
		var spr:FlxSprite = new FlxSprite(0, 0);
		if (imgOk('title/logo'))
		{
			spr.loadGraphic(Paths.image('title/logo'));
			spr.setGraphicSize(LOGO_WIDTH);
			spr.updateHitbox();
			spr.antialiasing = ClientPrefs.data.antialiasing;
		}
		else
		{
			trace('Title: images/title/logo.png nao encontrado');
			spr.makeGraphic(8, 8, 0x00000000);
			spr.visible = false;
		}
		logoBaseX = (FlxG.width - spr.width) / 2;
		logoBaseScale = spr.scale.x;
		spr.x = logoBaseX;
		spr.y = LOGO_Y;
		return spr;
	}

	function buildScene()
	{
		// cenário: fundo + teto (de trás pra frente)
		makeLayer("0");
		for (n in ["8b", "8", "7", "6b", "6", "5", "4", "3", "2", "1"])
			makeLayer(n);

		// escurece o cenário quando a luz cai
		darkOverlay = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF000000);
		darkOverlay.alpha = 0;
		add(darkOverlay);

		head   = makeLayer("199966");
		light1 = makeLayer("IMG_8571");
		light2 = makeLayer("IMG_8578");
		chars  = makeLayer("IMG_8573");

		// logo em cima dos personagens (brilho aditivo atrás, logo na frente)
		logoGlow = makeLogo();
		logoGlow.blend = BlendMode.ADD;
		logoGlow.alpha = 0;
		add(logoGlow);

		logo = makeLogo();
		add(logo);
	}

	// logo dançando devagar + reagindo à luz
	function updateLogo(elapsed:Float, l1:Float)
	{
		// dança lenta e suave
		var dx:Float = Math.sin(titleTime * 0.7) * 10;
		var dy:Float = Math.sin(titleTime * 1.1) * 8;
		var ang:Float = Math.sin(titleTime * 0.9) * 3;
		var sc:Float = logoBaseScale * (1 + Math.sin(titleTime * 1.4) * 0.02);

		// quando a luz falha a logo treme um pouco
		var dark:Float = 1 - l1;
		var shakeX:Float = FlxG.random.float(-1, 1) * dark * 4;
		var shakeY:Float = FlxG.random.float(-1, 1) * dark * 3;

		logo.x = logoBaseX + dx + shakeX;
		logo.y = LOGO_Y + dy + shakeY;
		logo.angle = ang;
		logo.scale.set(sc, sc);

		// escurece com a luz (70 = bem escura, 255 = normal)
		var v:Int = Std.int(70 + 185 * l1);
		logo.color = FlxColor.fromRGB(v, v, v);

		// brilho aditivo: forte com luz acesa, some no apagão
		logoGlow.x = logo.x;
		logoGlow.y = logo.y;
		logoGlow.angle = logo.angle;
		logoGlow.scale.set(sc * 1.06, sc * 1.06);
		logoGlow.alpha = l1 * (0.28 + Math.sin(titleTime * 2.2) * 0.08);
	}

	// escolhe o próximo passo do pisca
	function nextFlickerStep()
	{
		if (flickState == "steady")
		{
			// depois de um tempo estável, começa uma sequência de piscadas
			flickState = "burst";
			burstLeft = FlxG.random.int(3, 8);
			flickTimer = 0;
		}
		else if (flickState == "burst")
		{
			if (burstLeft > 0)
			{
				burstLeft--;
				// ora quase apagada, ora quase normal, em tempos irregulares
				lightTarget = FlxG.random.bool(55) ? FlxG.random.float(0.0, 0.35) : FlxG.random.float(0.6, 1.0);
				flickTimer = FlxG.random.float(0.02, 0.14);
			}
			else if (!comingBack && FlxG.random.bool(35))
			{
				// apagão de verdade
				flickState = "off";
				lightTarget = 0;
				flickTimer = FlxG.random.float(0.4, 1.3);
			}
			else
			{
				flickState = "steady";
				comingBack = false;
				lightTarget = 1;
				flickTimer = FlxG.random.float(1.5, 5);
			}
		}
		else // off -> volta falhando antes de estabilizar
		{
			flickState = "burst";
			comingBack = true;
			burstLeft = FlxG.random.int(2, 4);
			flickTimer = 0;
		}
	}

	function updateScene(elapsed:Float)
	{
		titleTime += elapsed;

		flickTimer -= elapsed;
		while (flickTimer <= 0) nextFlickerStep();

		// apaga rápido, acende mais devagar (como lâmpada de verdade)
		var speed:Float = lightTarget > lightLevel ? 25 : 60;
		lightLevel += (lightTarget - lightLevel) * Math.min(1, speed * elapsed);
		lightLevel2 += (lightTarget - lightLevel2) * Math.min(1, speed * 0.5 * elapsed);

		// leve oscilação (zumbido) quando estável
		var hum:Float = Math.sin(titleTime * 47) * 0.02 + Math.sin(titleTime * 13) * 0.015;
		var l1:Float = Math.max(0, Math.min(1, lightLevel + hum * lightLevel));
		var l2:Float = Math.max(0, Math.min(1, lightLevel2 + hum * lightLevel2));

		light1.alpha = l1;
		light2.alpha = l2;
		darkOverlay.alpha = (1 - l1) * 0.75;

		// olhos aparecem mais forte no escuro
		head.alpha = 0.85 + (1 - l1) * 0.15;

		updateLogo(elapsed, l1);
	}

	var transitioning:Bool = false;

	override function update(elapsed:Float)
	{
		if (FlxG.sound.music != null)
			Conductor.songPosition = FlxG.sound.music.time;
		// FlxG.watch.addQuick('amp', FlxG.sound.music.amplitude);

		var pressedEnter:Bool = FlxG.keys.justPressed.ENTER || controls.ACCEPT;

		#if mobile
		for (touch in FlxG.touches.list)
		{
			if (touch.justPressed)
			{
				pressedEnter = true;
			}
		}
		#end

		var gamepad:FlxGamepad = FlxG.gamepads.lastActive;

		if (gamepad != null)
		{
			if (gamepad.justPressed.START)
				pressedEnter = true;

			#if switch
			if (gamepad.justPressed.B)
				pressedEnter = true;
			#end
		}

		if (head != null)
			updateScene(elapsed);

		if (initialized && !transitioning && skippedIntro && pressedEnter)
		{
			FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);

			transitioning = true;
			// FlxG.sound.music.stop();

			FlxG.camera.fade(0xFF000000, 0.8, false, function()
			{
				// a câmera já está preta: pula a transição padrão para não escurecer duas vezes
				FlxTransitionableState.skipNextTransIn = true;
				MusicBeatState.switchState(new MainMenuState());
				closedState = true;
			});
		}

		if (initialized && pressedEnter && !skippedIntro)
		{
			skipIntro();
		}

		super.update(elapsed);
	}

	function getIntroTextShit():Array<Array<String>>
	{
		#if MODS_ALLOWED
		var firstArray:Array<String> = Mods.mergeAllTextsNamed('data/introText.txt');
		#else
		var fullText:String = Assets.getText(Paths.txt('introText'));
		var firstArray:Array<String> = fullText.split('\n');
		#end
		var swagGoodArray:Array<Array<String>> = [];

		for (i in firstArray)
		{
			swagGoodArray.push(i.split('--'));
		}

		return swagGoodArray;
	}

	// texto da intro na fonte vcr.ttf (no lugar do Alphabet)
	function makeIntroText(text:String):FlxText
	{
		var t:FlxText = new FlxText(0, 0, FlxG.width, text, INTRO_FONT_SIZE);
		t.setFormat(Paths.font('vcr.ttf'), INTRO_FONT_SIZE, FlxColor.WHITE, CENTER);
		t.antialiasing = ClientPrefs.data.antialiasing;
		return t;
	}

	function createCoolText(textArray:Array<String>, ?offset:Float = 0)
	{
		for (i in 0...textArray.length)
		{
			var money:FlxText = makeIntroText(textArray[i]);
			money.screenCenter(X);
			money.y += (i * 60) + 200 + offset;
			if(credGroup != null && textGroup != null)
			{
				credGroup.add(money);
				textGroup.add(money);
			}
		}
	}

	function addMoreText(text:String, ?offset:Float = 0)
	{
		if(textGroup != null && credGroup != null) {
			var coolText:FlxText = makeIntroText(text);
			coolText.screenCenter(X);
			coolText.y += (textGroup.length * 60) + 200 + offset;
			credGroup.add(coolText);
			textGroup.add(coolText);
		}
	}

	function deleteCoolText()
	{
		while (textGroup.members.length > 0)
		{
			credGroup.remove(textGroup.members[0], true);
			textGroup.remove(textGroup.members[0], true);
		}
	}

	private var sickBeats:Int = 0; //Basically curBeat but won't be skipped if you hold the tab or resize the screen
	override function beatHit()
	{
		super.beatHit();

		if(!closedState)
		{
			sickBeats++;
			switch (sickBeats)
			{
				case 1:
					//FlxG.sound.music.stop();
					FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
					FlxG.sound.music.fadeIn(4, 0, 0.7);
				case 2:
					createCoolText(['Funkbots Arcade By'], 40);
				case 4:
					addMoreText('K.Y Productions', 40);
					addMoreText('Mr. Cat', 40);
				case 5:
					deleteCoolText();
				case 6:
					createCoolText(['Not associated', 'with'], -40);
				case 8:
					addMoreText('Melocoton', -40);
					ngSpr.visible = true;
				case 9:
					deleteCoolText();
					ngSpr.visible = false;
				case 10:
					createCoolText([curWacky[0]]);
				case 12:
					addMoreText(curWacky[1]);
				case 13:
					deleteCoolText();
				case 14:
					addMoreText('Nico's');
				case 15:
					addMoreText('Funkbots');
				case 16:
					addMoreText('Deluxe'); // credTextShit.text += '\nFunkin';

				case 17:
					skipIntro();
			}
		}
	}

	var skippedIntro:Bool = false;
	function skipIntro():Void
	{
		if (!skippedIntro)
		{
			remove(ngSpr);
			remove(credGroup);
			FlxG.camera.flash(FlxColor.WHITE, 4);
			skippedIntro = true;
		}
	}
}
