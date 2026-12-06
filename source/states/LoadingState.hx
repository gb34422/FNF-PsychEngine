package states;

import lime.app.Future;
import sys.thread.FixedThreadPool;
import haxe.Json;
import lime.utils.Assets;
import openfl.display.BitmapData;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;
import flixel.graphics.FlxGraphic;
import flixel.system.FlxAssets;
import flixel.FlxState;
import flixel.text.FlxText;
import flixel.util.FlxGradient;
import flixel.util.FlxTimer;
import flixel.input.keyboard.FlxKey;
import flixel.addons.display.FlxRuntimeShader;
import openfl.filters.BitmapFilter;
import openfl.filters.ShaderFilter;

import flash.media.Sound;

import backend.Song;
import backend.StageData;
import objects.Character;

import sys.thread.Thread;
import sys.thread.Mutex;

import objects.Note;
import objects.NoteSplash;

#if HSCRIPT_ALLOWED
import psychlua.HScript;
import crowplexus.iris.Iris;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
#end

#if cpp
@:headerCode('
#include <iostream>
#include <thread>
')
#end
/**
 * Nico's Funkbots - tela de loading.
 * Sistema de carregamento (threads, preload, checkLoaded...) do LoadingState original do Psych 1.0.4,
 * com o visual do NicoLoadingScreen.hx (Codename Engine): fundo em camadas das backrooms,
 * ícone "N" girando, contador "loading... x/total", dicas, teclas e botão skip.
 */
class LoadingState extends MusicBeatState
{
	public static var loaded:Int = 0;
	public static var loadMax:Int = 0;

	static var originalBitmapKeys:Map<String, String> = [];
	static var requestedBitmaps:Map<String, BitmapData> = [];
	static var mutex:Mutex;
	static var threadPool:FixedThreadPool = null;

	// ---------------- CONFIG (Nico) ----------------
	static final FAKE_LOADING:Bool = true; // true = sempre mostra a tela por LOAD_TIME segundos (carregamento "demorado")
	static final TOTAL_ITEMS:Int = 331;    // total mostrado no contador "loading... x/total"
	static final LOAD_TIME:Float = 8.0;
	static final STALL_CHANCE:Int = 8;     // % de chance de travar a cada 0.06s
	static final SPIN_SPEED:Float = 3.0;
	static final ICON_SIZE:Int = 96;
	static final WALK_CYCLE:Float = 7.0;

	static final USE_CRT:Bool = true;
	static final CRT_CURVATURE:Float = 0.12;
	static final CRT_SCANLINE:Float = 0.22;
	static final CRT_ABERRATION:Float = 0.0035;
	static final CRT_VIGNETTE:Float = 0.35;
	static final CRT_NOISE:Float = 0.05;
	static final CRT_FLICKER:Float = 0.025;

	static final TIPS:Array<String> = [
		"tip: the lights flicker for a reason",
		"tip: don't stay in the dark for too long",
		"tip: not every hallway leads somewhere",
		"tip: if you hear it, keep moving"
	];

	// [texto mostrado, id da tecla em ClientPrefs.keyBinds]
	static final CONTROLS:Array<Array<String>> = [
		['left', 'note_left'],
		['down', 'note_down'],
		['up', 'note_up'],
		['right', 'note_right']
	];

	function new(target:FlxState, stopMusic:Bool)
	{
		this.target = target;
		this.stopMusic = stopMusic;
		
		super();
	}

	inline static public function loadAndSwitchState(target:FlxState, stopMusic = false, intrusive:Bool = true)
		MusicBeatState.switchState(getNextState(target, stopMusic, intrusive));
	
	var target:FlxState = null;
	var stopMusic:Bool = false;
	var dontUpdate:Bool = false;

	var barGroup:FlxSpriteGroup;
	var bar:FlxSprite;
	var barWidth:Int = 0;
	var intendedPercent:Float = 0;
	var curPercent:Float = 0;
	var stateChangeDelay:Float = 0;

	// visual do Nico
	var nicoMode:Bool = false;
	var BASE:Float = 1.0;
	var bgBack:FlxSprite;
	var wall1:FlxSprite;
	var wall2:FlxSprite;
	var icon:FlxSprite;
	var iconScale:Float = 1.0;
	var statusTxt:FlxText;
	var tipTxt:FlxText;
	var skipBtn:FlxSprite;
	var skipTxt:FlxText;
	var crtShader:FlxRuntimeShader = null;

	var shownItems:Int = 0;
	var effT:Float = 0;
	var stall:Float = 0;
	var tick:Float = 0;
	var t:Float = 0;
	var spin:Float = 0;
	var flickerLeft:Float = 0;
	var flickerWait:Float = 2.0;
	var readyDelay:Float = -1;
	var skipped:Bool = false;

	#if HSCRIPT_ALLOWED
	var hscript:HScript;
	#end
	override function create()
	{
		persistentUpdate = true;
		barGroup = new FlxSpriteGroup();
		add(barGroup);

		var barBack:FlxSprite = new FlxSprite(0, 660).makeGraphic(1, 1, FlxColor.BLACK);
		barBack.scale.set(FlxG.width - 300, 25);
		barBack.updateHitbox();
		barBack.screenCenter(X);
		barGroup.add(barBack);

		bar = new FlxSprite(barBack.x + 5, barBack.y + 5).makeGraphic(1, 1, FlxColor.WHITE);
		bar.scale.set(0, 15);
		bar.updateHitbox();
		barGroup.add(bar);
		barWidth = Std.int(barBack.width - 10);

		#if HSCRIPT_ALLOWED
		if(Mods.currentModDirectory != null && Mods.currentModDirectory.trim().length > 0)
		{
			var scriptPath:String = 'mods/${Mods.currentModDirectory}/data/LoadingScreen.hx'; //mods/My-Mod/data/LoadingScreen.hx
			if(FileSystem.exists(scriptPath))
			{
				try
				{
					hscript = new HScript(null, scriptPath);
					hscript.set('getLoaded', function() return loaded);
					hscript.set('getLoadMax', function() return loadMax);
					hscript.set('barBack', barBack);
					hscript.set('bar', bar);
	
					if(hscript.exists('onCreate'))
					{
						hscript.call('onCreate');
						trace('initialized hscript interp successfully: $scriptPath');
						return super.create();
					}
					else
					{
						trace('"$scriptPath" contains no \"onCreate" function, stopping script.');
					}
				}
				catch(e:IrisError)
				{
					var pos:HScriptInfos = cast {fileName: scriptPath, showLine: false};
					Iris.error(Printer.errorToString(e, false), pos);
					var hscript:HScript = cast (Iris.instances.get(scriptPath), HScript);
				}
				if(hscript != null) hscript.destroy();
				hscript = null;
			}
		}
		#end

		// ---------------- NICO LOADING SCREEN ----------------
		nicoMode = true;
		barGroup.visible = false; // a barra do Psych fica só para scripts HScript

		FlxG.mouse.visible = true;
		FlxG.camera.bgColor = 0xFF000000;

		BASE = FlxG.height / 1007;

		bgBack = makeLayer('backrooms');
		wall2 = makeLayer('wall2');
		wall1 = makeLayer('wall1');

		var dark:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF000000);
		dark.alpha = 0.35;
		add(dark);
		var gTop:FlxSprite = FlxGradient.createGradientFlxSprite(FlxG.width, 200, [0xDD000000, 0x00000000]);
		add(gTop);
		var gBot:FlxSprite = FlxGradient.createGradientFlxSprite(FlxG.width, 260, [0x00000000, 0xEE000000]);
		gBot.y = FlxG.height - 260;
		add(gBot);

		icon = new FlxSprite();
		if (imgOk('loading/icon'))
			icon.loadGraphic(Paths.image('loading/icon'));
		else
		{
			icon.makeGraphic(8, 8, 0x00000000);
			icon.visible = false;
		}
		icon.setGraphicSize(ICON_SIZE, 0);
		icon.updateHitbox();
		icon.antialiasing = ClientPrefs.data.antialiasing;
		iconScale = icon.scale.x;
		add(icon);

		statusTxt = makeText('loading... ' + TOTAL_ITEMS + '/' + TOTAL_ITEMS, 34, 0xFFFFFFFF);
		var groupW:Float = ICON_SIZE + 18 + statusTxt.width;
		var startX:Float = (FlxG.width - groupW) / 2;
		var cy:Float = FlxG.height * 0.46;
		icon.setPosition(startX, cy - icon.height / 2);
		statusTxt.setPosition(startX + ICON_SIZE + 18, cy - statusTxt.height / 2);
		statusTxt.text = 'loading... 0/' + TOTAL_ITEMS;

		tipTxt = makeText(TIPS[FlxG.random.int(0, TIPS.length - 1)], 22, 0xFFA8ABB3);
		tipTxt.x = (FlxG.width - tipTxt.width) / 2;
		tipTxt.y = cy + 62;

		skipBtn = new FlxSprite().makeGraphic(200, 50, 0xFF2A2E38);
		skipBtn.alpha = 0.85;
		skipBtn.x = (FlxG.width - 200) / 2;
		skipBtn.y = tipTxt.y + 52;
		add(skipBtn);
		skipTxt = makeText('skip', 30, 0xFFFFFFFF);
		skipTxt.x = skipBtn.x + (200 - skipTxt.width) / 2;
		skipTxt.y = skipBtn.y + (50 - skipTxt.height) / 2;

		buildControls();

		if (USE_CRT)
			setupCRT();

		super.create();

		if (!FAKE_LOADING && stateChangeDelay <= 0 && checkLoaded())
		{
			dontUpdate = true;
			onLoad();
		}
	}

	// ---------------- HELPERS (Nico) ----------------
	function imgOk(key:String):Bool
		return Paths.fileExists('images/' + key + '.png', IMAGE);

	function makeText(str:String, size:Int, color:FlxColor):FlxText
	{
		var tx:FlxText = new FlxText(0, 0, 0, str, size);
		tx.setFormat(Paths.font('vcr.ttf'), size, color);
		tx.antialiasing = ClientPrefs.data.antialiasing;
		add(tx);
		return tx;
	}

	function makeLayer(name:String):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite();
		var key:String = 'loading/' + name;
		if (imgOk(key))
		{
			spr.loadGraphic(Paths.image(key));
			spr.antialiasing = ClientPrefs.data.antialiasing;
		}
		else
		{
			trace('Loading screen: images/' + key + '.png nao encontrado');
			spr.makeGraphic(8, 8, 0x00000000);
			spr.visible = false;
		}
		spr.screenCenter();
		spr.scale.set(BASE, BASE); // a origem fica no centro da imagem
		add(spr);
		return spr;
	}

	function getKeyLabel(bind:String, fallback:String):String
	{
		var keys:Array<FlxKey> = ClientPrefs.keyBinds.get(bind);
		if (keys != null)
		{
			for (k in keys)
			{
				if (k == FlxKey.NONE)
					continue;
				var name:String = FlxKey.toStringMap.get(k);
				if (name != null)
					return name;
			}
		}
		return fallback.toUpperCase();
	}

	function buildControls()
	{
		var items:Array<{box:FlxSprite, kt:FlxText, lab:FlxText, boxW:Float, w:Float}> = [];
		var totalW:Float = 0.0;
		var gap:Float = 64;
		for (c in CONTROLS)
		{
			var kt:FlxText = makeText(getKeyLabel(c[1], c[0]), 18, 0xFFFFFFFF);
			var lab:FlxText = makeText(c[0], 24, 0xFFE6E6E6);
			var boxW:Float = Math.max(40, kt.width + 20);
			var box:FlxSprite = new FlxSprite().makeGraphic(Std.int(boxW), 36, 0xFF1B1E26);
			box.alpha = 0.9;
			insert(members.indexOf(kt), box); // a caixa fica atrás do texto da tecla
			items.push({box: box, kt: kt, lab: lab, boxW: boxW, w: boxW + 12 + lab.width});
			totalW += boxW + 12 + lab.width;
		}
		totalW += gap * (items.length - 1);
		var x:Float = (FlxG.width - totalW) / 2;
		var y:Float = FlxG.height - 62;
		for (it in items)
		{
			it.box.setPosition(x, y);
			it.kt.setPosition(x + (it.boxW - it.kt.width) / 2, y + (36 - it.kt.height) / 2);
			it.lab.setPosition(x + it.boxW + 12, y + (36 - it.lab.height) / 2);
			x += it.w + gap;
		}
	}

	function setupCRT()
	{
		var frag:String = Paths.getTextFromFile('shaders/CRT.frag');
		if (frag == null || frag.length == 0)
		{
			trace('Loading screen: shaders/CRT.frag nao encontrado, CRT desativado');
			return;
		}
		try
		{
			crtShader = new FlxRuntimeShader(frag, null);
			crtShader.setFloat('time', 0.0);
			crtShader.setFloat('curvature', CRT_CURVATURE);
			crtShader.setFloat('scanlineStrength', CRT_SCANLINE);
			crtShader.setFloat('aberration', CRT_ABERRATION);
			crtShader.setFloat('vignetteStrength', CRT_VIGNETTE);
			crtShader.setFloat('noiseStrength', CRT_NOISE);
			crtShader.setFloat('flicker', CRT_FLICKER);
			var filters:Array<BitmapFilter> = [new ShaderFilter(crtShader)];
			FlxG.camera.filters = filters;
		}
		catch (e:Dynamic)
		{
			trace('Loading screen: CRT falhou: ' + e);
			crtShader = null;
		}
	}

	function wallAnim(spr:FlxSprite, p:Float, fadeIn:Float)
	{
		var m:Float = BASE * (1 + p * 0.8);
		spr.scale.set(m, m);
		var a:Float = 1.0;
		if (fadeIn > 0 && p < fadeIn) a = p / fadeIn;
		if (p > 0.75) a = Math.min(a, 1 - (p - 0.75) / 0.25);
		spr.alpha = a;
	}

	function addBehindBar(obj:flixel.FlxBasic)
	{
		insert(members.indexOf(barGroup), obj);
	}

	var transitioning:Bool = false;
	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (dontUpdate) return;

		if (nicoMode)
			updateNico(elapsed);
		else
			updateScripted(elapsed);
	}

	function updateNico(elapsed:Float)
	{
		t += elapsed;
		if (crtShader != null) crtShader.setFloat('time', t);

		// ícone girando
		spin += elapsed * SPIN_SPEED;
		icon.scale.x = iconScale * Math.cos(spin);

		// paredes se aproximando (efeito de andar pelo corredor)
		var p1:Float = (t / WALK_CYCLE) % 1.0;
		var p2:Float = ((t / WALK_CYCLE) + 0.5) % 1.0;
		wallAnim(wall1, p1, 0.0);
		wallAnim(wall2, p2, 0.25);

		// luz piscando
		flickerWait -= elapsed;
		if (flickerWait <= 0)
		{
			flickerLeft = FlxG.random.float(0.05, 0.25);
			flickerWait = FlxG.random.float(1.5, 5.0);
		}
		if (flickerLeft > 0)
		{
			flickerLeft -= elapsed;
			bgBack.alpha = FlxG.random.float(0.55, 0.9);
		}
		else bgBack.alpha = 0.92 + 0.08 * Math.sin(t * 2);

		if (transitioning) return;

		// carregamento real (threads do Psych)
		var realDone:Bool = !finishedLoading && checkLoaded();
		var realFrac:Float = realDone ? 1.0 : (loadMax > 0 ? loaded / loadMax : 0.0);

		// contador mostrado: progresso "fake" limitado pelo progresso real
		if (FAKE_LOADING)
		{
			if (shownItems < TOTAL_ITEMS)
			{
				if (stall > 0) stall -= elapsed;
				else
				{
					effT += elapsed;
					tick += elapsed;
					if (tick >= 0.06)
					{
						tick = 0;
						if (FlxG.random.bool(STALL_CHANCE)) stall = FlxG.random.float(0.3, 0.9);
					}
				}
				var want:Int = Math.floor(TOTAL_ITEMS * Math.min(1, effT / LOAD_TIME));
				var cap:Int = Math.floor(TOTAL_ITEMS * realFrac);
				shownItems = Std.int(Math.max(shownItems, Math.min(want, cap)));
			}
		}
		else shownItems = Math.floor(TOTAL_ITEMS * realFrac);
		statusTxt.text = 'loading... ' + shownItems + '/' + TOTAL_ITEMS;

		// skip: pula a espera fake, mas ainda espera o carregamento real terminar
		var over:Bool = FlxG.mouse.overlaps(skipBtn);
		skipBtn.color = over ? 0xFFFFFFFF : 0xFFBBBBBB;
		skipBtn.alpha = over ? 1 : 0.85;
		if ((over && FlxG.mouse.justPressed) || controls.ACCEPT)
		{
			effT = LOAD_TIME;
			stall = 0;
			skipped = true;
		}

		// terminou: espera um instante e sai com fade
		if (realDone && shownItems >= TOTAL_ITEMS)
		{
			if (readyDelay < 0) readyDelay = skipped ? 0 : 0.6;
			readyDelay -= elapsed;
			if (readyDelay <= 0)
			{
				transitioning = true;
				statusTxt.text = 'loading... ' + TOTAL_ITEMS + '/' + TOTAL_ITEMS;
				FlxG.camera.fade(0xFF000000, 0.4, false, function()
				{
					onLoad();
				});
			}
		}
	}

	// Caminho original do Psych (usado quando o mod tem data/LoadingScreen.hx)
	function updateScripted(elapsed:Float)
	{
		if (!transitioning)
		{
			if (!finishedLoading && checkLoaded())
			{
				if(stateChangeDelay <= 0)
				{
					transitioning = true;
					onLoad();
					return;
				}
				else stateChangeDelay = Math.max(0, stateChangeDelay - elapsed);
			}
			intendedPercent = loaded / loadMax;
		}

		if (curPercent != intendedPercent)
		{
			if (Math.abs(curPercent - intendedPercent) < 0.001) curPercent = intendedPercent;
			else curPercent = FlxMath.lerp(intendedPercent, curPercent, Math.exp(-elapsed * 15));

			bar.scale.x = barWidth * curPercent;
			bar.updateHitbox();
		}
		
		#if HSCRIPT_ALLOWED
		if(hscript != null)
		{
			if(hscript.exists('onUpdate')) hscript.call('onUpdate', [elapsed]);
			return;
		}
		#end
	}

	override function destroy()
	{
		#if HSCRIPT_ALLOWED
		if(hscript != null)
		{
			if(hscript.exists('onDestroy')) hscript.call('onDestroy');
			hscript.destroy();
		}
		hscript = null;
		#end

		if (crtShader != null && FlxG.camera != null)
			FlxG.camera.filters = [];
		crtShader = null;
		if (nicoMode) FlxG.mouse.visible = false;
		super.destroy();
	}
	
	var finishedLoading:Bool = false;
	function onLoad()
	{
		_loaded();

		if (stopMusic && FlxG.sound.music != null)
			FlxG.sound.music.stop();

		FlxG.camera.visible = false;
		MusicBeatState.switchState(target);
		transitioning = true;
		finishedLoading = true;
	}

	static function _loaded()
	{
		loaded = 0;
		loadMax = 0;
		initialThreadCompleted = true;
		isIntrusive = false;

		FlxTransitionableState.skipNextTransIn = true;
		if (threadPool != null) threadPool.shutdown(); // kill all workers safely
		threadPool = null;
		mutex = null;
	}

	public static function checkLoaded():Bool
	{
		for (key => bitmap in requestedBitmaps)
		{
			if (bitmap != null && Paths.cacheBitmap(originalBitmapKeys.get(key), bitmap) != null) {} //trace('finished preloading image $key');
			else trace('failed to cache image $key');
		}
		requestedBitmaps.clear();
		originalBitmapKeys.clear();
		// trace('we checked if loaded');
		return (loaded >= loadMax && initialThreadCompleted);
	}

	public static function loadNextDirectory()
	{
		var directory:String = 'shared';
		var weekDir:String = StageData.forceNextDirectory;
		StageData.forceNextDirectory = null;

		if (weekDir != null && weekDir.length > 0 && weekDir != '') directory = weekDir;

		Paths.setCurrentLevel(directory);
		trace('Setting asset folder to ' + directory);
	}

	static var isIntrusive:Bool = false;
	static function getNextState(target:FlxState, stopMusic = false, intrusive:Bool = true):FlxState
	{
		#if !SHOW_LOADING_SCREEN
		intrusive = false;
		#end

		LoadingState.isIntrusive = intrusive;
		_startPool();
		loadNextDirectory();

		if(intrusive)
			return new LoadingState(target, stopMusic);
		
		if (stopMusic && FlxG.sound.music != null)
			FlxG.sound.music.stop();

		while(true)
		{
			if(checkLoaded())
			{
				_loaded();
				break;
			}
			else Sys.sleep(0.001);
		}
		return target;
	}

	static var imagesToPrepare:Array<String> = [];
	static var soundsToPrepare:Array<String> = [];
	static var musicToPrepare:Array<String> = [];
	static var songsToPrepare:Array<String> = [];
	public static function prepare(images:Array<String> = null, sounds:Array<String> = null, music:Array<String> = null)
	{
		if (images != null) imagesToPrepare = imagesToPrepare.concat(images);
		if (sounds != null) soundsToPrepare = soundsToPrepare.concat(sounds);
		if (music != null) musicToPrepare = musicToPrepare.concat(music);
	}

	static var initialThreadCompleted:Bool = true;
	static var dontPreloadDefaultVoices:Bool = false;
	static function _startPool()
	{
		#if MULTITHREADED_LOADING
		// Due to the Main thread and Discord thread, we decrease it by 2.
		var threadCount:Int = Std.int(Math.max(1, getCPUThreadsCount() - #if DISCORD_ALLOWED 2 #else 1 #end));
		#else
		var threadCount:Int = 1;
		#end
		threadPool = new FixedThreadPool(threadCount);
	}

	public static function prepareToSong()
	{
		if(PlayState.SONG == null)
		{
			imagesToPrepare = [];
			soundsToPrepare = [];
			musicToPrepare = [];
			songsToPrepare = [];
			loaded = 0;
			loadMax = 0;
			initialThreadCompleted = true;
			isIntrusive = false;
			return;
		}

		_startPool();
		imagesToPrepare = [];
		soundsToPrepare = [];
		musicToPrepare = [];
		songsToPrepare = [];

		initialThreadCompleted = false;
		var threadsCompleted:Int = 0;
		var threadsMax:Int = 0;
		function completedThread()
		{
			threadsCompleted++;
			if(threadsCompleted == threadsMax)
			{
				clearInvalids();
				startThreads();
				initialThreadCompleted = true;
			}
		}

		var song:SwagSong = PlayState.SONG;
		var folder:String = Paths.formatToSongPath(Song.loadedSongName);
		new Future<Bool>(() -> {
			// LOAD NOTE IMAGE
			var noteSkin:String = Note.defaultNoteSkin;
			if(PlayState.SONG.arrowSkin != null && PlayState.SONG.arrowSkin.length > 1) noteSkin = PlayState.SONG.arrowSkin;
	
			var customSkin:String = noteSkin + Note.getNoteSkinPostfix();
			if(Paths.fileExists('images/$customSkin.png', IMAGE)) noteSkin = customSkin;
			imagesToPrepare.push(noteSkin);
			//

			// LOAD NOTE SPLASH IMAGE
			var noteSplash:String = NoteSplash.defaultNoteSplash;
			if(PlayState.SONG.splashSkin != null && PlayState.SONG.splashSkin.length > 0) noteSplash = PlayState.SONG.splashSkin;
			else noteSplash += NoteSplash.getSplashSkinPostfix();
			imagesToPrepare.push(noteSplash);

			try
			{
				var path:String = Paths.json('$folder/preload');
				var json:Dynamic = null;

				#if MODS_ALLOWED
				var moddyFile:String = Paths.modsJson('$folder/preload');
				if (FileSystem.exists(moddyFile)) json = Json.parse(File.getContent(moddyFile));
				else json = Json.parse(File.getContent(path));
				#else
				json = Json.parse(Assets.getText(path));
				#end

				if(json != null)
				{
					var imgs:Array<String> = [];
					var snds:Array<String> = [];
					var mscs:Array<String> = [];
					for (asset in Reflect.fields(json))
					{
						var filters:Int = Reflect.field(json, asset);
						var asset:String = asset.trim();

						if(filters < 0 || StageData.validateVisibility(filters))
						{
							if(asset.startsWith('images/'))
								imgs.push(asset.substr('images/'.length));
							else if(asset.startsWith('sounds/'))
								snds.push(asset.substr('sounds/'.length));
							else if(asset.startsWith('music/'))
								mscs.push(asset.substr('music/'.length));
						}
					}
					prepare(imgs, snds, mscs);
				}
			}
			catch(e:Dynamic) {}
			return true;
		}, isIntrusive)
		.then((_) -> new Future<Bool>(() -> {
			if (song.stage == null || song.stage.length < 1)
				song.stage = StageData.vanillaSongStage(folder);

			var stageData:StageFile = StageData.getStageFile(song.stage);
			if (stageData != null)
			{
				var imgs:Array<String> = [];
				var snds:Array<String> = [];
				var mscs:Array<String> = [];
				if(stageData.preload != null)
				{
					for (asset in Reflect.fields(stageData.preload))
					{
						var filters:Int = Reflect.field(stageData.preload, asset);
						var asset:String = asset.trim();

						if(filters < 0 || StageData.validateVisibility(filters))
						{
							if(asset.startsWith('images/'))
								imgs.push(asset.substr('images/'.length));
							else if(asset.startsWith('sounds/'))
								snds.push(asset.substr('sounds/'.length));
							else if(asset.startsWith('music/'))
								mscs.push(asset.substr('music/'.length));
						}
					}
				}
				
				if (stageData.objects != null)
				{
					for (sprite in stageData.objects)
					{
						if(sprite.type == 'sprite' || sprite.type == 'animatedSprite')
							if((sprite.filters < 0 || StageData.validateVisibility(sprite.filters)) && !imgs.contains(sprite.image))
								imgs.push(sprite.image);
					}
				}
				prepare(imgs, snds, mscs);
			}

			songsToPrepare.push('$folder/Inst');

			var player1:String = song.player1;
			var player2:String = song.player2;
			var gfVersion:String = song.gfVersion;
			var prefixVocals:String = song.needsVoices ? '$folder/Voices' : null;
			if (gfVersion == null) gfVersion = 'gf';

			dontPreloadDefaultVoices = false;
			preloadCharacter(player1, prefixVocals);
			if (!dontPreloadDefaultVoices && prefixVocals != null)
			{
				if(Paths.fileExists('$prefixVocals-Player.${Paths.SOUND_EXT}', SOUND, false, 'songs') && Paths.fileExists('$prefixVocals-Opponent.${Paths.SOUND_EXT}', SOUND, false, 'songs'))
				{
					songsToPrepare.push('$prefixVocals-Player');
					songsToPrepare.push('$prefixVocals-Opponent');
				}
				else if(Paths.fileExists('$prefixVocals.${Paths.SOUND_EXT}', SOUND, false, 'songs'))
					songsToPrepare.push(prefixVocals);
			}

			if (player2 != player1)
			{
				threadsMax++;
				threadPool.run(() -> {
					try { preloadCharacter(player2, prefixVocals); } catch (e:Dynamic) {}
					completedThread();
				});
			}
			if (!stageData.hide_girlfriend && gfVersion != player2 && gfVersion != player1)
			{
				threadsMax++;
				threadPool.run(() -> {
					try { preloadCharacter(gfVersion); } catch (e:Dynamic) {}
					completedThread();
				});
			}

			if(threadsCompleted == threadsMax)
			{
				clearInvalids();
				startThreads();
				initialThreadCompleted = true;
			}
			return true;
		}, isIntrusive))
		.onError((err:Dynamic) -> {
			trace('ERROR! while preparing song: $err');
		});
	}

	public static function clearInvalids()
	{
		clearInvalidFrom(imagesToPrepare, 'images', '.png', IMAGE);
		clearInvalidFrom(soundsToPrepare, 'sounds', '.${Paths.SOUND_EXT}', SOUND);
		clearInvalidFrom(musicToPrepare, 'music',' .${Paths.SOUND_EXT}', SOUND);
		clearInvalidFrom(songsToPrepare, 'songs', '.${Paths.SOUND_EXT}', SOUND, 'songs');

		for (arr in [imagesToPrepare, soundsToPrepare, musicToPrepare, songsToPrepare])
			while (arr.contains(null))
				arr.remove(null);
	}

	static function clearInvalidFrom(arr:Array<String>, prefix:String, ext:String, type:AssetType, ?parentFolder:String = null)
	{
		for (folder in arr.copy())
		{
			var nam:String = folder.trim();
			if(nam.endsWith('/'))
			{
				for (subfolder in Mods.directoriesWithFile(Paths.getSharedPath(), '$prefix/$nam'))
				{
					for (file in FileSystem.readDirectory(subfolder))
					{
						if(file.endsWith(ext))
						{
							var toAdd:String = nam + haxe.io.Path.withoutExtension(file);
							if(!arr.contains(toAdd)) arr.push(toAdd);
						}
					}
				}

				//trace('Folder detected! ' + folder);
			}
		}

		var i:Int = 0;
		while(i < arr.length)
		{

			var member:String = arr[i];
			var myKey = '$prefix/$member$ext';
			if(parentFolder == 'songs') myKey = '$member$ext';

			//trace('attempting on $prefix: $myKey');
			var doTrace:Bool = false;
			if(member.endsWith('/') || (!Paths.fileExists(myKey, type, false, parentFolder) && (doTrace = true)))
			{
				arr.remove(member);
				if(doTrace) trace('Removed invalid $prefix: $member');
			}
			else i++;
		}
	}

	public static function startThreads()
	{
		mutex = new Mutex();
		loadMax = imagesToPrepare.length + soundsToPrepare.length + musicToPrepare.length + songsToPrepare.length;
		loaded = 0;

		//then start threads
		_threadFunc();
	}

	static function _threadFunc()
	{
		_startPool();
		for (sound in soundsToPrepare) initThread(() -> preloadSound('sounds/$sound'), 'sound $sound');
		for (music in musicToPrepare) initThread(() -> preloadSound('music/$music'), 'music $music');
		for (song in songsToPrepare) initThread(() -> preloadSound(song, 'songs', true, false), 'song $song');

		// for images, they get to have their own thread
		for (image in imagesToPrepare) initThread(() -> preloadGraphic(image), 'image $image');
	}

	static function initThread(func:Void->Dynamic, traceData:String)
	{
		// trace('scheduled $func in threadPool');
		#if debug
		var threadSchedule = Sys.time();
		#end
		threadPool.run(() -> {
			#if debug
			var threadStart = Sys.time();
			trace('$traceData took ${threadStart - threadSchedule}s to start preloading');
			#end

			try {
				if (func() != null) {
					#if debug
					var diff = Sys.time() - threadStart;
					trace('finished preloading $traceData in ${diff}s');
					#end
				} else trace('ERROR! fail on preloading $traceData ');
			}
			catch(e:Dynamic) {
				trace('ERROR! fail on preloading $traceData: $e');
			}
			// mutex.acquire();
			loaded++;
			// mutex.release();
		});
	}

	inline private static function preloadCharacter(char:String, ?prefixVocals:String)
	{
		try
		{
			var path:String = Paths.getPath('characters/$char.json', TEXT);
			#if MODS_ALLOWED
			var character:Dynamic = Json.parse(File.getContent(path));
			#else
			var character:Dynamic = Json.parse(Assets.getText(path));
			#end

			var isAnimateAtlas:Bool = false;
			var img:String = character.image;
			img = img.trim();
			#if flxanimate
			var animToFind:String = Paths.getPath('images/$img/Animation.json', TEXT);
			if (#if MODS_ALLOWED FileSystem.exists(animToFind) || #end Assets.exists(animToFind))
				isAnimateAtlas = true;
			#end

			if(!isAnimateAtlas)
			{
				var split:Array<String> = img.split(',');
				for (file in split)
				{
					imagesToPrepare.push(file.trim());
				}
			}
			#if flxanimate
			else
			{
				for (i in 0...10)
				{
					var st:String = '$i';
					if(i == 0) st = '';
	
					if(Paths.fileExists('images/$img/spritemap$st.png', IMAGE))
					{
						//trace('found Sprite PNG');
						imagesToPrepare.push('$img/spritemap$st');
						break;
					}
				}
			}
			#end
	
			if (prefixVocals != null && character.vocals_file != null && character.vocals_file.length > 0)
			{
				songsToPrepare.push(prefixVocals + "-" + character.vocals_file);
				if(char == PlayState.SONG.player1) dontPreloadDefaultVoices = true;
			}
		}
		catch(e:haxe.Exception)
		{
			trace(e.details());
		}
	}

	// thread safe sound loader
	static function preloadSound(key:String, ?path:String, ?modsAllowed:Bool = true, ?beepOnNull:Bool = true):Null<Sound>
	{
		var file:String = Paths.getPath(Language.getFileTranslation(key) + '.${Paths.SOUND_EXT}', SOUND, path, modsAllowed);

		//trace('precaching sound: $file');
		if(!Paths.currentTrackedSounds.exists(file))
		{
			if (#if sys FileSystem.exists(file) || #end OpenFlAssets.exists(file, SOUND))
			{
				var sound:Sound = #if sys Sound.fromFile(file) #else OpenFlAssets.getSound(file, false) #end;
				mutex.acquire();
				Paths.currentTrackedSounds.set(file, sound);
				mutex.release();
			}
			else if (beepOnNull)
			{
				trace('SOUND NOT FOUND: $key, PATH: $path');
				FlxG.log.error('SOUND NOT FOUND: $key, PATH: $path');
				return FlxAssets.getSound('flixel/sounds/beep');
			}
		}
		mutex.acquire();
		Paths.localTrackedAssets.push(file);
		mutex.release();

		return Paths.currentTrackedSounds.get(file);
	}

	// thread safe sound loader
	static function preloadGraphic(key:String):Null<BitmapData>
	{
		try {
			var requestKey:String = 'images/$key';
			#if TRANSLATIONS_ALLOWED requestKey = Language.getFileTranslation(requestKey); #end
			if(requestKey.lastIndexOf('.') < 0) requestKey += '.png';

			if (!Paths.currentTrackedAssets.exists(requestKey))
			{
				var file:String = Paths.getPath(requestKey, IMAGE);
				if (#if sys FileSystem.exists(file) || #end OpenFlAssets.exists(file, IMAGE))
				{
					#if sys
					var bitmap:BitmapData = BitmapData.fromFile(file);
					#else
					var bitmap:BitmapData = OpenFlAssets.getBitmapData(file, false);
					#end

					mutex.acquire();
					requestedBitmaps.set(file, bitmap);
					originalBitmapKeys.set(file, requestKey);
					mutex.release();
					return bitmap;
				}
				else trace('no such image $key exists');
			}

			return Paths.currentTrackedAssets.get(requestKey).bitmap;
		}
		catch(e:haxe.Exception)
		{
			trace('ERROR! fail on preloading image $key');
		}

		return null;
	}
	
	#if cpp
	@:functionCode('
		return std::thread::hardware_concurrency();
    	')
	@:noCompletion
    	public static function getCPUThreadsCount():Int
    	{
        	return -1;
    	}
    	#end
}
