package states;

import flixel.FlxCamera;
import flixel.group.FlxGroup;
import flixel.text.FlxText;
import flixel.util.FlxTimer;
import flixel.effects.FlxFlicker;
import flixel.util.FlxColor;
import flixel.addons.display.FlxRuntimeShader;
import openfl.filters.BitmapFilter;
import openfl.filters.ShaderFilter;
import lime.app.Application;

import backend.Song;
import backend.Difficulty;
import backend.WeekData;

import states.editors.MasterEditorMenu;
import options.OptionsState;

typedef BgLayer = {
	var spr:FlxSprite;
	var bx:Float;
	var by:Float;
	var factor:Float;
}

/**
 * Nico's Funkbots - menu principal.
 * Estrutura do MainMenuState original do Psych Engine 1.0.4,
 * com o visual/comportamento do NicoMainMenu.hx (Codename Engine).
 */
class MainMenuState extends MusicBeatState
{
	public static var psychEngineVersion:String = '1.0.4'; // This is also used for Discord RPC
	public static var curSelected:Int = 0;
	var allowMouse:Bool = true; //Turn this off to block mouse movement in menus

	var menuItems:FlxTypedGroup<FlxText>;

	// Ids das opções (o texto mostrado troca "_" por espaço).
	// Para ter o menu de mods do Psych, adicione 'mods' aqui.
	var optionShit:Array<String> = [
		'story_mode',
		'freeplay',
		'shop',
		'settings',
		'credits',
		'quit'
	];

	// ---------------- CONFIG ----------------
	static final AREAS:Array<String> = ['russia', 'maze', 'backrooms'];

	static final BG_FOLDER:String = 'mainmenubackgrounds/';
	static final BG_FIRST:Int = 0;
	static final BG_LAST:Int = 8;

	static final STORY_SECTIONS:Array<String> = ['backrooms', 'mall', 'maze', 'russia'];

	// Cada seção usa a week weeks/nn<secao>.json (nnmall, nnbackrooms, nnmaze, nnrussia).
	// As músicas vêm do campo "songs" da week. Os charts precisam se chamar
	// data/<musica>/<musica>-hard.json
	static final STORY_DIFFICULTY:String = 'Hard';

	static final MIXES:Array<String> = ['freakyMenu', 'offsetSong'];

	static final MENU_X:Float = 70;
	static final MENU_Y:Float = 250;
	static final MENU_STEP:Float = 62;
	static final MENU_SELECTED_SHIFT:Float = 30;
	static final MENU_FONT_SIZE:Int = 44;
	static final ALPHA_UNSELECTED:Float = 0.4;
	static final BG_OVERSCAN:Float = 1.2;

	static final LOGO_X:Float = 0;
	static final LOGO_Y:Float = 0;
	static final LOGO_SCALE:Float = 3.0;
	static final LOGO_WIDTH:Float = 360;

	static final PLAYER_X_OFFSET:Float = 40;
	static final PLAYER_Y_OFFSET:Float = 60;
	static final PLAYER_SCALE:Float = 1.0;
	static final PLAYER_WIDTH:Float = 190;

	static final STORY_IMG_SELECTED_SCALE:Float = 0.42;
	static final STORY_IMG_UNSELECTED_SCALE:Float = 0.4;
	static final STORY_SPACING:Float = 0;
	static final STORY_ROW_Y:Float = 0;
	static final STORY_UNSELECTED_ALPHA:Float = 0.5;
	static final STORY_LOCKED_ALPHA:Float = 0.5;

	static final DIM_ALPHA:Float = 0.6;
	static final BLUR_MAX:Float = 4.0;

	static final DIALOG_BOX_SCALE:Float = 1.0;
	static final SPAWN_SCALE:Float = 0.5;
	static final SPAWN_X:Float = 0;
	static final SPAWN_Y:Float = 0;
	static final CANCEL_SCALE:Float = 1.0;
	static final CANCEL_X:Float = 160;
	static final CANCEL_Y:Float = 200;
	static final DIALOG_TEXT_X:Float = 0;
	static final DIALOG_TEXT_Y:Float = 250;
	static final DIALOG_TEXT_WIDTH:Float = 0.8;

	static final SWAY_SPEED:Float = 0.9;
	static final SWAY_X:Float = 46;
	static final SWAY_Y:Float = 12;
	static final JITTER_SPEED:Float = 0.7;
	static final JITTER_X:Float = 22;
	static final JITTER_Y:Float = 9;
	static final ROLL_DEG:Float = 0.7;
	static final KICK_MIN:Float = 1.6;
	static final KICK_MAX:Float = 4.5;
	static final KICK_FORCE:Float = 55;
	static final KICK_DECAY:Float = 3.2;
	static final PARALLAX_LOCKED:Float = 1.0;

	static final USE_CRT:Bool = true;
	static final CRT_CURVATURE:Float = 0.12;
	static final CRT_SCANLINE:Float = 0.22;
	static final CRT_ABERRATION:Float = 0.0035;
	static final CRT_VIGNETTE:Float = 0.35;
	static final CRT_NOISE:Float = 0.05;
	static final CRT_FLICKER:Float = 0.025;

	// ---------------- ESTADO ----------------
	var AREA_FOLDER:Map<String, String> = new Map<String, String>();
	var SECTION_WEEKS:Map<String, String> = new Map<String, String>();

	var currentSection:Int = 0;
	var storySectionIndex:Int = 0;
	var randomWeek:Int = 0;
	var isTweening:Bool = false;
	var isSelection:Bool = false;
	var dialogChoice:Int = 0;
	var dialogFocus:Int = 0;
	var sectionChosen:Bool = false;
	var mixIndex:Int = 0;

	var bgSets:Map<String, Array<BgLayer>> = new Map<String, Array<BgLayer>>();
	var bgAlpha:Map<String, Float> = new Map<String, Float>();

	var logo:FlxSprite;
	var recordPlayer:FlxSprite;
	var nowPlaying:FlxText;
	var mixTxt:FlxText;
	var versionTxt:FlxText;

	var dialog:FlxGroup;
	var dialogAlpha:Float = 0.0;
	var dialogTween:FlxTween = null;
	var dBox:FlxSprite;
	var dSpawn:FlxSprite;
	var dCancel:FlxSprite;
	var dSpawnLbl:FlxText;
	var dCancelLbl:FlxText;
	var dText:FlxText;
	var sectionSpritesDialog:Array<FlxSprite> = [];

	var camDialog:FlxCamera;
	var camAchievement:FlxCamera;
	var blurShader:FlxRuntimeShader = null;
	var dimOverlay:FlxSprite;
	var tweenAlpha:FlxTween = null;
	var tweenAlphaOut:FlxTween = null;

	var perm:Array<Int> = [];
	var perlinMulti:Float = 1.0;
	var camT:Float = 0.0;
	var camX:Float = 0.0;
	var camY:Float = 0.0;
	var camRoll:Float = 0.0;
	var kickX:Float = 0.0;
	var kickY:Float = 0.0;
	var kickTimer:Float = 1.5;
	var crts:Array<FlxRuntimeShader> = [];

	static var showOutdatedWarning:Bool = true;
	override function create()
	{
		super.create();

		#if MODS_ALLOWED
		Mods.pushGlobalMods();
		#end
		Mods.loadTopMod();

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence("In the Menus", null);
		#end

		persistentUpdate = persistentDraw = true;

		// cada seção do Story Mode é uma week: weeks/nnmall.json, nnbackrooms.json...
		WeekData.reloadWeekFiles(true);
		for (sec in STORY_SECTIONS)
			SECTION_WEEKS.set(sec, 'nn' + sec);

		if (FlxG.sound.music == null || !FlxG.sound.music.playing)
			FlxG.sound.playMusic(Paths.music(MIXES[mixIndex]), 0);

		seed();
		randomWeek = FlxG.random.int(0, AREAS.length - 1);
		currentSection = randomWeek;

		camDialog = new FlxCamera();
		camDialog.bgColor = 0x00000000;
		FlxG.cameras.add(camDialog, false);

		camAchievement = new FlxCamera();
		camAchievement.bgColor = 0x00000000;
		FlxG.cameras.add(camAchievement, false);

		buildBackgrounds();

		var staticTv:FlxSprite = loadAnim('mainmenu/static', 'idle', 'static idle', 24, true);
		cover(staticTv);
		staticTv.alpha = 0.12;
		staticTv.scrollFactor.set();
		add(staticTv);

		var scan:FlxSprite = loadImg('mainmenu/scanlines');
		if (scan.visible)
		{
			scan.setGraphicSize(FlxG.width, FlxG.height);
			scan.updateHitbox();
		}
		scan.alpha = 0.25;
		scan.scrollFactor.set();
		add(scan);

		var hex:FlxSprite = loadImg('mainmenu/hex');
		hex.scrollFactor.set();
		add(hex);

		logo = loadImg('mainmenu/logo');
		fitWidth(logo, LOGO_WIDTH);
		logo.scale.set(logo.scale.x * LOGO_SCALE, logo.scale.y * LOGO_SCALE);
		logo.updateHitbox();
		logo.setPosition(LOGO_X, LOGO_Y);
		add(logo);

		menuItems = new FlxTypedGroup<FlxText>();
		add(menuItems);

		for (num => option in optionShit)
			createMenuItem(option, MENU_X, MENU_Y + num * MENU_STEP).ID = num;

		buildRecordPlayer();

		versionTxt = makeText(8, FlxG.height - 24, 0, "Nico's Funkbots Deluxe — Psych Engine v" + psychEngineVersion, 14, LEFT);
		add(versionTxt);

		buildDialog();
		setupShaders();

		changeSection(0, false);
		changeItem(0, false);
		updateText();
		checkFridayAchievement();

		#if CHECK_FOR_UPDATES
		if (showOutdatedWarning && ClientPrefs.data.checkForUpdates && substates.OutdatedSubState.updateVersion != psychEngineVersion) {
			persistentUpdate = false;
			showOutdatedWarning = false;
			openSubState(new substates.OutdatedSubState());
		}
		#end
	}

	function createMenuItem(name:String, x:Float, y:Float):FlxText
	{
		var menuItem:FlxText = makeText(x, y, 0, StringTools.replace(name, '_', ' '), MENU_FONT_SIZE, LEFT);
		menuItem.alpha = ALPHA_UNSELECTED;
		menuItem.scrollFactor.set();
		menuItems.add(menuItem);
		return menuItem;
	}

	var selectedSomethin:Bool = false;

	var timeNotMoving:Float = 0;
	override function update(elapsed:Float)
	{
		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.8)
			FlxG.sound.music.volume = Math.min(FlxG.sound.music.volume + 0.5 * elapsed, 0.8);

		updateCamera(elapsed);
		for (s in crts)
			s.setFloat('time', camT);

		if (!selectedSomethin)
		{
			if (isSelection)
				updateDialog();
			else
				updateMenu(elapsed);
		}

		super.update(elapsed);
	}

	function updateMenu(elapsed:Float)
	{
		if (controls.UI_UP_P)
			changeItem(-1);

		if (controls.UI_DOWN_P)
			changeItem(1);

		var allowMouse:Bool = allowMouse;
		if (allowMouse && ((FlxG.mouse.deltaScreenX != 0 && FlxG.mouse.deltaScreenY != 0) || FlxG.mouse.justPressed)) //FlxG.mouse.deltaScreenX/Y checks is more accurate than FlxG.mouse.justMoved
		{
			allowMouse = false;
			FlxG.mouse.visible = true;
			timeNotMoving = 0;

			var dist:Float = -1;
			var distItem:Int = -1;
			for (i in 0...optionShit.length)
			{
				var memb:FlxText = menuItems.members[i];
				if (FlxG.mouse.overlaps(memb))
				{
					var distance:Float = Math.sqrt(Math.pow(memb.getGraphicMidpoint().x - FlxG.mouse.screenX, 2) + Math.pow(memb.getGraphicMidpoint().y - FlxG.mouse.screenY, 2));
					if (dist < 0 || distance < dist)
					{
						dist = distance;
						distItem = i;
						allowMouse = true;
					}
				}
			}

			if (distItem != -1 && curSelected != distItem)
			{
				curSelected = distItem;
				changeItem();
			}
		}
		else
		{
			timeNotMoving += elapsed;
			if (timeNotMoving > 2) FlxG.mouse.visible = false;
		}

		if (FlxG.keys.justPressed.C)
			changeMix();

		if (controls.BACK)
		{
			selectedSomethin = true;
			FlxG.mouse.visible = false;
			sfx('cancel', 1);
			MusicBeatState.switchState(new TitleState());
			return;
		}

		if (controls.ACCEPT || (FlxG.mouse.justPressed && allowMouse))
		{
			var option:String = optionShit[curSelected];
			var item:FlxText = menuItems.members[curSelected];
			FlxG.mouse.visible = false;

			// Story Mode abre o diálogo de seções em vez de trocar de state
			if (option == 'story_mode')
			{
				selectWeek();
				return;
			}

			sfx('confirm', 1);
			selectedSomethin = true;

			FlxFlicker.flicker(item, 1, ClientPrefs.data.flashing ? 0.06 : 0.15, false, false, function(flick:FlxFlicker)
			{
				switch (option)
				{
					case 'freeplay':
						MusicBeatState.switchState(new FreeplayState());

					#if MODS_ALLOWED
					case 'mods':
						MusicBeatState.switchState(new ModsMenuState());
					#end

					case 'credits':
						MusicBeatState.switchState(new CreditsState());
					case 'settings':
						MusicBeatState.switchState(new OptionsState());
						OptionsState.onPlayState = false;
						if (PlayState.SONG != null)
						{
							PlayState.SONG.arrowSkin = null;
							PlayState.SONG.splashSkin = null;
							PlayState.stageUI = 'normal';
						}
					case 'shop':
						// No Codename abria um ModState('ShopState'); aqui fica o aviso até existir um state próprio
						showToast('Shop', 'Coming soon!');
						restoreMenu();
					case 'quit':
						Application.current.window.close();
					default:
						trace('Menu Item ${option} doesn\'t do anything');
						restoreMenu();
				}
			});

			for (memb in menuItems)
			{
				if (memb == item)
					continue;

				FlxTween.tween(memb, {alpha: 0}, 0.4, {ease: FlxEase.quadOut});
			}
		}
		#if desktop
		else if (controls.justPressed('debug_1'))
		{
			selectedSomethin = true;
			FlxG.mouse.visible = false;
			MusicBeatState.switchState(new MasterEditorMenu());
		}
		#end
	}

	function changeItem(change:Int = 0, playSound:Bool = true)
	{
		curSelected = FlxMath.wrap(curSelected + change, 0, optionShit.length - 1);
		if (playSound)
			sfx('scroll', 0.7);

		for (i in 0...menuItems.length)
		{
			var t:FlxText = menuItems.members[i];
			FlxTween.cancelTweensOf(t);
			var sel:Bool = (i == curSelected);
			FlxTween.tween(t, {x: MENU_X + (sel ? MENU_SELECTED_SHIFT : 0), alpha: sel ? 1 : ALPHA_UNSELECTED}, 0.4, {ease: FlxEase.quintOut});
		}
	}

	function restoreMenu()
	{
		selectedSomethin = false;
		for (t in menuItems)
		{
			t.visible = true;
			FlxTween.cancelTweensOf(t);
		}
		changeItem(0, false);
	}

	// ---------------- HELPERS ----------------
	function imgOk(key:String):Bool
		return Paths.fileExists('images/' + key + '.png', IMAGE);

	function atlasOk(key:String):Bool
		return imgOk(key) && Paths.fileExists('images/' + key + '.xml', TEXT);

	function pathOk(path:String):Bool
	{
		if (openfl.utils.Assets.exists(path))
			return true;
		#if sys
		return sys.FileSystem.exists(path);
		#else
		return false;
		#end
	}

	function sfx(kind:String, vol:Float)
	{
		var list:Array<String> = switch (kind)
		{
			case 'scroll': ['scrollMenu', 'menu/scroll'];
			case 'confirm': ['confirmMenu', 'menu/confirm'];
			case 'cancel': ['cancelMenu', 'menu/cancel'];
			default: [];
		}
		for (n in list)
		{
			if (Paths.fileExists('sounds/' + n + '.ogg', SOUND))
			{
				FlxG.sound.play(Paths.sound(n), vol);
				return;
			}
		}
	}

	function loadImg(key:String):FlxSprite
	{
		var s = new FlxSprite();
		if (imgOk(key))
			s.loadGraphic(Paths.image(key));
		else
		{
			s.makeGraphic(8, 8, 0x00000000);
			s.visible = false;
		}
		s.antialiasing = ClientPrefs.data.antialiasing;
		return s;
	}

	function loadImgOr(keys:Array<String>, w:Int, h:Int, color:FlxColor):FlxSprite
	{
		var s = new FlxSprite();
		for (k in keys)
		{
			if (imgOk(k))
			{
				s.loadGraphic(Paths.image(k));
				s.antialiasing = ClientPrefs.data.antialiasing;
				return s;
			}
		}
		s.makeGraphic(w, h, color);
		s.antialiasing = ClientPrefs.data.antialiasing;
		return s;
	}

	function loadAnim(key:String, anim:String, prefix:String, fps:Int, loop:Bool):FlxSprite
	{
		var s = new FlxSprite();
		if (atlasOk(key))
		{
			s.frames = Paths.getSparrowAtlas(key);
			s.animation.addByPrefix(anim, prefix, fps, loop);
			if (!s.animation.exists(anim) && s.frames != null)
			{
				// o prefixo não existe no XML: tenta o prefixo do primeiro frame, depois todos os frames
				trace('Prefixo "' + prefix + '" nao encontrado em ' + key + '.xml, usando fallback');
				if (s.frames.frames.length > 0)
				{
					var firstName:String = s.frames.frames[0].name;
					var found:String = ~/[0-9]+$/.replace(firstName, '');
					if (found.length > 0)
						s.animation.addByPrefix(anim, found, fps, loop);
				}
				if (!s.animation.exists(anim))
					s.animation.add(anim, [for (i in 0...s.frames.numFrames) i], fps, loop);
			}
			if (s.animation.exists(anim))
				s.animation.play(anim);
		}
		else
		{
			s.makeGraphic(8, 8, 0x00000000);
			s.visible = false;
		}
		s.antialiasing = ClientPrefs.data.antialiasing;
		return s;
	}

	function fitWidth(s:FlxSprite, w:Float)
	{
		if (s.frameWidth <= 0)
			return;
		var k = w / s.frameWidth;
		s.scale.set(k, k);
		s.updateHitbox();
	}

	function cover(s:FlxSprite)
	{
		if (s.frameWidth <= 0 || s.frameHeight <= 0)
			return;
		var k = Math.max(FlxG.width / s.frameWidth, FlxG.height / s.frameHeight) * BG_OVERSCAN;
		s.scale.set(k, k);
		s.updateHitbox();
		s.screenCenter();
	}

	function makeText(x:Float, y:Float, w:Float, txt:String, size:Int, align:FlxTextAlign):FlxText
	{
		var t = new FlxText(x, y, w, txt, size);
		var f = pathOk(Paths.font('worksans.ttf')) ? Paths.font('worksans.ttf') : Paths.font('vcr.ttf');
		t.setFormat(f, size, FlxColor.WHITE, align);
		t.antialiasing = ClientPrefs.data.antialiasing;
		return t;
	}

	// ---------------- PERLIN NOISE ----------------
	function seed()
	{
		var p = [for (i in 0...256) i];
		for (i in 0...256)
		{
			var j = FlxG.random.int(0, 255);
			var tmp = p[i];
			p[i] = p[j];
			p[j] = tmp;
		}
		perm = p.concat(p);
	}

	function fade(t:Float):Float
		return t * t * t * (t * (t * 6 - 15) + 10);

	function grad(hash:Int, x:Float, y:Float):Float
	{
		var h = hash & 7;
		var u = h < 4 ? x : y;
		var v = h < 4 ? y : x;
		return ((h & 1) == 0 ? u : -u) + ((h & 2) == 0 ? v : -v);
	}

	function noise(x:Float, y:Float):Float
	{
		var xi = Math.floor(x) & 255;
		var yi = Math.floor(y) & 255;
		var xf = x - Math.floor(x);
		var yf = y - Math.floor(y);
		var u = fade(xf);
		var v = fade(yf);
		var aa = perm[perm[xi] + yi];
		var ab = perm[perm[xi] + yi + 1];
		var ba = perm[perm[xi + 1] + yi];
		var bb = perm[perm[xi + 1] + yi + 1];
		var x1 = FlxMath.lerp(grad(aa, xf, yf), grad(ba, xf - 1, yf), u);
		var x2 = FlxMath.lerp(grad(ab, xf, yf - 1), grad(bb, xf - 1, yf - 1), u);
		return FlxMath.lerp(x1, x2, v);
	}

	// ---------------- BACKGROUNDS ----------------
	function areaFolder(area:String):String
		return AREA_FOLDER.exists(area) ? AREA_FOLDER.get(area) : BG_FOLDER;

	function buildLayerSet(folder:String)
	{
		if (bgSets.exists(folder))
			return;
		var layers:Array<BgLayer> = [];
		for (i in BG_FIRST...(BG_LAST + 1))
		{
			var key = folder + i;
			if (!imgOk(key))
				continue;
			var spr = loadImg(key);
			cover(spr);
			spr.scrollFactor.set();
			spr.alpha = 0;
			add(spr);
			layers.push({
				spr: spr,
				bx: spr.x,
				by: spr.y,
				factor: PARALLAX_LOCKED
			});
		}
		bgSets.set(folder, layers);
		bgAlpha.set(folder, 0.0);
	}

	function buildBackgrounds()
	{
		for (area in AREAS)
			buildLayerSet(areaFolder(area));
	}

	function setSetAlpha(folder:String, v:Float)
	{
		bgAlpha.set(folder, v);
		var set = bgSets.get(folder);
		if (set == null)
			return;
		for (l in set)
			l.spr.alpha = v;
	}

	function updateCamera(elapsed:Float)
	{
		camT += elapsed;

		kickTimer -= elapsed;
		if (kickTimer <= 0)
		{
			kickTimer = FlxG.random.float(KICK_MIN, KICK_MAX);
			kickX += FlxG.random.float(-1, 1) * KICK_FORCE;
			kickY += FlxG.random.float(-1, 1) * KICK_FORCE * 0.35;
		}
		var decay = Math.exp(-elapsed * KICK_DECAY);
		kickX *= decay;
		kickY *= decay;

		var w = camT * SWAY_SPEED;
		camX = (Math.sin(w) * SWAY_X + Math.sin(w * 2.31 + 1.7) * SWAY_X * 0.3 + noise(camT * JITTER_SPEED, 3.1) * JITTER_X + kickX) * perlinMulti;
		camY = (Math.sin(w * 0.7 + 0.9) * SWAY_Y + noise(7.7, camT * JITTER_SPEED) * JITTER_Y + kickY) * perlinMulti;
		camRoll = (Math.sin(w * 0.83 + 2.1) * ROLL_DEG + noise(camT * JITTER_SPEED, 11.3) * ROLL_DEG * 0.5) * perlinMulti;

		var limX = Math.max(0, FlxG.width * (BG_OVERSCAN - 1) / 2 - 16);
		var limY = Math.max(0, FlxG.height * (BG_OVERSCAN - 1) / 2 - 16);

		for (folder in bgSets.keys())
		{
			if (bgAlpha.get(folder) <= 0)
				continue;
			for (l in bgSets.get(folder))
			{
				l.spr.x = l.bx + FlxMath.bound(camX * l.factor, -limX, limX);
				l.spr.y = l.by + FlxMath.bound(camY * l.factor, -limY, limY);
				l.spr.angle = camRoll;
			}
		}
	}

	function changeSection(huh:Int, playSound:Bool)
	{
		if (isTweening)
			return;

		var prev = AREAS[currentSection];
		currentSection = FlxMath.wrap(currentSection + huh, 0, AREAS.length - 1);
		var cur = AREAS[currentSection];
		var prevF = areaFolder(prev);
		var curF = areaFolder(cur);

		if (playSound && huh != 0)
			sfx('scroll', 0.7);

		if (tweenAlpha != null) tweenAlpha.cancel();
		if (tweenAlphaOut != null) tweenAlphaOut.cancel();

		isTweening = true;
		if (huh != 0 && prevF != curF)
			tweenAlphaOut = FlxTween.num(bgAlpha.get(prevF), 0, 0.4, {ease: FlxEase.quintOut}, function(v:Float)
			{
				setSetAlpha(prevF, v);
			});
		else
			for (f in bgSets.keys())
				if (f != curF)
					setSetAlpha(f, 0);

		tweenAlpha = FlxTween.num(bgAlpha.get(curF), 1, 0.4, {ease: FlxEase.quintOut, onComplete: changingCallback}, function(v:Float)
		{
			setSetAlpha(curF, v);
		});
	}

	function changingCallback(t:FlxTween)
	{
		isTweening = false;
	}

	// ---------------- RECORD PLAYER / DIALOG ----------------
	function buildRecordPlayer()
	{
		var playerKey:String = 'record player freeplay';
		for (k in ['record player freeplay', 'freeplay/record player', 'record_player', 'recordplayer'])
		{
			if (atlasOk(k))
			{
				playerKey = k;
				break;
			}
		}
		if (!atlasOk(playerKey))
			trace('Record player: atlas nao encontrado (images/' + playerKey + '.png + .xml)');

		recordPlayer = loadAnim(playerKey, 'idle', 'disco', 24, true);
		recordPlayer.scrollFactor.set();
		fitWidth(recordPlayer, PLAYER_WIDTH);
		recordPlayer.scale.set(recordPlayer.scale.x * PLAYER_SCALE, recordPlayer.scale.y * PLAYER_SCALE);
		recordPlayer.updateHitbox();
		recordPlayer.setPosition(FlxG.width - recordPlayer.width - PLAYER_X_OFFSET, FlxG.height - recordPlayer.height - PLAYER_Y_OFFSET);
		add(recordPlayer);

		nowPlaying = makeText(FlxG.width - 360, FlxG.height - 52, 330, 'now playing:', 16, RIGHT);
		add(nowPlaying);
		mixTxt = makeText(FlxG.width - 360, FlxG.height - 30, 330, 'Mix #1', 16, RIGHT);
		add(mixTxt);
	}

	function buildDialog()
	{
		dialog = new FlxGroup();

		dimOverlay = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF000000);
		dimOverlay.scrollFactor.set();
		dimOverlay.alpha = 0;
		dialog.add(dimOverlay);

		dBox = loadImgOr(['mainmenu/box'], 900, 520, 0xEE101018);
		var kBox = Math.min(DIALOG_BOX_SCALE, Math.min(FlxG.width * 0.96 / dBox.frameWidth, FlxG.height * 0.96 / dBox.frameHeight));
		dBox.scale.set(kBox, kBox);
		dBox.updateHitbox();
		dBox.screenCenter();
		dialog.add(dBox);

		sectionSpritesDialog = [];
		for (i in 0...STORY_SECTIONS.length)
		{
			var spr = loadImgOr(['sections/' + STORY_SECTIONS[i]], 600, 400, 0xFF444466);
			dialog.add(spr);
			sectionSpritesDialog.push(spr);
		}

		var spawnFound = imgOk('mainmenu/spawn');
		var cancelFound = imgOk('mainmenu/cancel') || imgOk('mainmenu/canel');
		dSpawn = loadImgOr(['mainmenu/spawn'], 180, 50, 0xFF2E7D32);
		dCancel = loadImgOr(['mainmenu/cancel', 'mainmenu/canel'], 180, 50, 0xFF8E2424);

		dSpawn.scale.set(SPAWN_SCALE, SPAWN_SCALE);
		dSpawn.updateHitbox();
		dSpawn.setPosition(FlxG.width / 2 + SPAWN_X - dSpawn.width / 2, FlxG.height / 2 + SPAWN_Y - dSpawn.height / 2);

		dCancel.scale.set(CANCEL_SCALE, CANCEL_SCALE);
		dCancel.updateHitbox();
		dCancel.setPosition(FlxG.width / 2 + CANCEL_X - dCancel.width / 2, FlxG.height / 2 + CANCEL_Y - dCancel.height / 2);

		var tw = FlxG.width * DIALOG_TEXT_WIDTH;
		dText = makeText(FlxG.width / 2 + DIALOG_TEXT_X - tw / 2, FlxG.height / 2 + DIALOG_TEXT_Y, tw, '', 18, CENTER);

		dialog.add(dText);
		dialog.add(dSpawn);
		dialog.add(dCancel);

		dSpawnLbl = makeText(dSpawn.x, dSpawn.y + dSpawn.height / 2 - 12, dSpawn.width, 'SPAWN', 22, CENTER);
		dCancelLbl = makeText(dCancel.x, dCancel.y + dCancel.height / 2 - 12, dCancel.width, 'CANCEL', 22, CENTER);
		dSpawnLbl.visible = !spawnFound;
		dCancelLbl.visible = !cancelFound;
		dialog.add(dSpawnLbl);
		dialog.add(dCancelLbl);

		dialog.cameras = [camDialog];
		dialog.visible = false;
		add(dialog);
		dialogAlpha = 0;
		applyDialogAlpha();
	}

	function selectWeek()
	{
		sfx('confirm', 0.7);
		isSelection = true;
		dialogFocus = 0;
		sectionChosen = false;
		dialogChoice = 1;
		storySectionIndex = 0;
		updateDialogSectionView();
		dialog.visible = true;
		refreshDialogButtons();
		tweenDialog(1, 0.25, false);
	}

	function updateDialogSectionView()
	{
		var curSecName = STORY_SECTIONS[storySectionIndex];
		var n = STORY_SECTIONS.length;

		for (i in 0...n)
		{
			var spr = sectionSpritesDialog[i];
			var isSelected = (i == storySectionIndex);
			var s = isSelected ? STORY_IMG_SELECTED_SCALE : STORY_IMG_UNSELECTED_SCALE;
			spr.scale.set(s, s);
			spr.updateHitbox();

			var cx = FlxG.width / 2 + (i - (n - 1) / 2) * STORY_SPACING;
			spr.x = cx - spr.width / 2;
			spr.y = FlxG.height / 2 - spr.height / 2 + STORY_ROW_Y;
		}

		var songsList = getWeekSongs(curSecName);
		var songsStr = (songsList.length > 0) ? songsList.join(', ') : '(week not found: ' + SECTION_WEEKS.get(curSecName) + ')';

		if (sectionChosen)
			dText.text = 'Section confirmed: ' + curSecName.toUpperCase() + '\nSongs: ' + songsStr + '\n< ← → Spawn/Cancel | Enter: Confirm | Esc: Change section >';
		else
			dText.text = 'Section: ' + curSecName.toUpperCase() + '\nSongs: ' + songsStr + '\n< ← → Choose | Enter: Select section (unlocks Spawn) | Esc: Exit >';

		applyDialogAlpha();
	}

	function applyDialogAlpha()
	{
		if (dimOverlay != null)
			dimOverlay.alpha = dialogAlpha * DIM_ALPHA;
		if (blurShader != null)
			blurShader.setFloat('strength', dialogAlpha * BLUR_MAX);

		dBox.alpha = dialogAlpha;

		for (i in 0...sectionSpritesDialog.length)
			sectionSpritesDialog[i].alpha = dialogAlpha * (i == storySectionIndex ? 1.0 : STORY_UNSELECTED_ALPHA);

		dText.alpha = dialogAlpha;

		var onButtons = (dialogFocus == 1);
		var a1 = sectionChosen ? (onButtons && dialogChoice == 0 ? 1 : 0.55) : STORY_LOCKED_ALPHA;
		var a2 = (onButtons && dialogChoice == 1) ? 1 : 0.55;
		dSpawn.alpha = dialogAlpha * a1;
		dCancel.alpha = dialogAlpha * a2;
		dSpawnLbl.alpha = dialogAlpha * a1;
		dCancelLbl.alpha = dialogAlpha * a2;
	}

	function refreshDialogButtons()
	{
		applyDialogAlpha();
	}

	function tweenDialog(to:Float, dur:Float, hideAtEnd:Bool)
	{
		if (dialogTween != null)
			dialogTween.cancel();
		dialogTween = FlxTween.num(dialogAlpha, to, dur, {
			ease: FlxEase.quintOut,
			onComplete: function(t:FlxTween)
			{
				if (hideAtEnd)
					dialog.visible = false;
			}
		}, function(v:Float)
		{
			dialogAlpha = v;
			applyDialogAlpha();
		});
	}

	function closeDialog()
	{
		isSelection = false;
		tweenDialog(0, 0.2, true);
	}

	function updateDialog()
	{
		if (dialogFocus == 0)
		{
			if (controls.UI_LEFT_P || controls.UI_RIGHT_P)
			{
				sfx('scroll', 0.7);
				storySectionIndex = FlxMath.wrap(storySectionIndex + (controls.UI_LEFT_P ? -1 : 1), 0, STORY_SECTIONS.length - 1);
				sectionChosen = false;
				updateDialogSectionView();
			}

			if (controls.UI_DOWN_P)
			{
				sfx('scroll', 0.7);
				dialogFocus = 1;
				dialogChoice = 1;
				refreshDialogButtons();
			}

			if (controls.BACK)
			{
				sfx('cancel', 1);
				closeDialog();
				return;
			}

			if (controls.ACCEPT)
			{
				sfx('confirm', 0.7);
				sectionChosen = true;
				dialogFocus = 1;
				dialogChoice = 0;
				updateDialogSectionView();
			}
			return;
		}

		if (controls.UI_LEFT_P || controls.UI_RIGHT_P)
		{
			if (sectionChosen)
			{
				sfx('scroll', 0.7);
				dialogChoice = 1 - dialogChoice;
				refreshDialogButtons();
			}
		}

		if (controls.UI_UP_P || controls.BACK)
		{
			sfx(controls.BACK ? 'cancel' : 'scroll', 0.7);
			dialogFocus = 0;
			sectionChosen = false;
			updateDialogSectionView();
			return;
		}

		if (controls.ACCEPT)
		{
			if (dialogChoice == 1 || !sectionChosen)
			{
				sfx('cancel', 1);
				closeDialog();
			}
			else
			{
				sfx('confirm', 1);
				isSelection = false;
				selectedSomethin = true;
				var chosenSec = STORY_SECTIONS[storySectionIndex];

				FlxFlicker.flicker(dSpawn, 1, ClientPrefs.data.flashing ? 0.06 : 0.15, false, false, function(f:FlxFlicker)
				{
					startSection(chosenSec);
				});
			}
		}
	}

	function startSection(secName:String)
	{
		var week:WeekData = getWeek(secName);
		var songsList:Array<String> = getWeekSongs(secName);
		if (week == null || songsList.length == 0)
		{
			failStart('Week not found or empty: ' + SECTION_WEEKS.get(secName));
			return;
		}

		try
		{
			// mesmo fluxo do StoryMenuState.selectWeek() do Psych 1.0.4
			WeekData.setDirectoryFromWeek(week);

			Difficulty.list = [STORY_DIFFICULTY];
			PlayState.storyDifficulty = 0;

			PlayState.storyPlaylist = songsList.copy();
			PlayState.isStoryMode = true;
			var weekIndex:Int = WeekData.weeksList.indexOf(SECTION_WEEKS.get(secName));
			PlayState.storyWeek = weekIndex < 0 ? 0 : weekIndex;

			var diffic = Difficulty.getFilePath(0);
			if (diffic == null) diffic = '';

			var first = PlayState.storyPlaylist[0].toLowerCase();
			var song = Song.loadFromJson(first + diffic, first);
			if (song == null)
			{
				failStart('Could not load chart: ' + first + diffic);
				return;
			}
			PlayState.SONG = song;
			PlayState.campaignScore = 0;
			PlayState.campaignMisses = 0;

			new FlxTimer().start(0.2, function(tmr:FlxTimer)
			{
				LoadingState.loadAndSwitchState(new PlayState(), true);
				FreeplayState.destroyFreeplayVocals();
			});
		}
		catch (e:Dynamic)
		{
			failStart('Could not start ' + secName);
			trace('Spawn failed: ' + e);
		}
	}

	function getWeek(sec:String):WeekData
		return WeekData.weeksLoaded.get(SECTION_WEEKS.get(sec));

	function getWeekSongs(sec:String):Array<String>
	{
		var out:Array<String> = [];
		var week:WeekData = getWeek(sec);
		if (week == null)
			return out;
		for (s in week.songs)
			out.push(Std.string(s[0]));
		return out;
	}

	// Falha ao iniciar a week: avisa, destrava o menu e fecha o seletor automaticamente
	function failStart(msg:String)
	{
		showToast('Story Mode', msg);
		selectedSomethin = false;
		dSpawn.visible = true; // o flicker do Spawn termina com ele escondido
		dialogFocus = 0;
		sectionChosen = false;
		dialogChoice = 1;
		sfx('cancel', 1);
		closeDialog();
	}

	// ---------------- SHADERS ----------------
	function makeShader(name:String):FlxRuntimeShader
	{
		var frag:String = Paths.getTextFromFile('shaders/' + name + '.frag');
		if (frag == null || frag.length == 0)
		{
			trace('Shader "' + name + '" nao encontrado em shaders/' + name + '.frag');
			return null;
		}
		try
		{
			return new FlxRuntimeShader(frag, null);
		}
		catch (e:Dynamic)
		{
			trace('Shader "' + name + '" falhou: ' + e);
			return null;
		}
	}

	function setupShaders()
	{
		var mainFilters:Array<BitmapFilter> = [];

		blurShader = makeShader('blur');
		if (blurShader != null)
		{
			blurShader.setFloat('strength', 0.0);
			mainFilters.push(new ShaderFilter(blurShader));
		}

		if (USE_CRT)
		{
			var cams:Array<FlxCamera> = [FlxG.camera, camDialog, camAchievement];
			for (c in cams)
			{
				var s = makeShader('CRT');
				if (s == null)
					continue;
				s.setFloat('time', 0.0);
				s.setFloat('curvature', CRT_CURVATURE);
				s.setFloat('scanlineStrength', CRT_SCANLINE);
				s.setFloat('aberration', CRT_ABERRATION);
				s.setFloat('vignetteStrength', CRT_VIGNETTE);
				s.setFloat('noiseStrength', CRT_NOISE);
				s.setFloat('flicker', CRT_FLICKER);
				crts.push(s);

				if (c == FlxG.camera)
					mainFilters.push(new ShaderFilter(s));
				else
					c.filters = [new ShaderFilter(s)];
			}
		}

		if (mainFilters.length > 0)
			FlxG.camera.filters = mainFilters;
	}

	// ---------------- MIX / CONQUISTA / TOAST ----------------
	function updateText()
	{
		mixTxt.text = 'Mix #' + (mixIndex + 1);
	}

	function changeMix()
	{
		if (MIXES.length < 2)
			return;
		mixIndex = FlxMath.wrap(mixIndex + 1, 0, MIXES.length - 1);
		FlxG.sound.playMusic(Paths.music(MIXES[mixIndex]), 0.8);
		if (recordPlayer != null && recordPlayer.animation.exists('idle'))
			recordPlayer.animation.play('idle', true);
		updateText();
	}

	function checkFridayAchievement()
	{
		var d = Date.now();
		if (d.getDay() == 5 && d.getHours() >= 18 && FlxG.save.data.nicoFunkbots_friday_night_play != true)
		{
			FlxG.save.data.nicoFunkbots_friday_night_play = true;
			FlxG.save.flush();
			sfx('confirm', 0.7);
			showToast('Friday Night Play', 'Play on a Friday night');
		}
	}

	function showToast(title:String, desc:String)
	{
		var bg = new FlxSprite(0, -100).makeGraphic(380, 80, 0xDD000000);
		bg.cameras = [camAchievement];
		bg.x = FlxG.width - 400;
		var t = makeText(bg.x + 14, bg.y + 10, 352, title, 22, LEFT);
		var d = makeText(bg.x + 14, bg.y + 42, 352, desc, 14, LEFT);
		t.cameras = [camAchievement];
		d.cameras = [camAchievement];
		add(bg);
		add(t);
		add(d);
		var parts:Array<FlxSprite> = [bg, t, d];
		for (p in parts)
			FlxTween.tween(p, {y: p.y + 120}, 0.5, {ease: FlxEase.quintOut});
		new FlxTimer().start(3.5, function(tmr:FlxTimer)
		{
			for (p in parts)
				FlxTween.tween(p, {y: p.y - 120, alpha: 0}, 0.5, {
					ease: FlxEase.quintIn,
					onComplete: function(tw:FlxTween)
					{
						remove(p, true);
						p.destroy();
					}
				});
		});
	}
}
