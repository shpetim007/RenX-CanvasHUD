/** Shared settings draft. Read the live SDK handler and leave it untouched
 * until Apply. A pending display test changes only the viewport. */
class Rx_HUD_CanvasSettingsData extends Rx_HUD_CanvasForm abstract;

enum ECanvasOption
{
	CS_Resolution, CS_Mode, CS_Preset, CS_AA, CS_Filter, CS_Gamma, CS_Vsync, CS_MSAA,
	CS_Blur, CS_Lights, CS_Shadows, CS_Texture, CS_Detail, CS_Mesh, CS_Effects, CS_ShadowQuality,
	CS_EnvShadows, CS_Composite, CS_Directional, CS_Projectile, CS_Bloom, CS_Threshold, CS_DOF, CS_AO,
	CS_Flares, CS_Distortion, CS_Drop, CS_StaticDecals, CS_DynamicDecals, CS_SmoothFPS, CS_Gore, CS_PhysX, CS_FOV, CS_FPS,
	CS_SFX, CS_Music, CS_Ambient, CS_Dialogue, CS_EVA, CS_Hit, CS_Autoplay, CS_Kill,
	CS_Mouse, CS_Pad, CS_Smoothing, CS_Invert, CS_Hand, CS_Reverse, CS_ADS, CS_Crouch, CS_Sprint,
	CS_HUDScale, CS_Map, CS_GameInfo, CS_TeamInfo, CS_Personal, CS_PTScene, CS_PT, CS_Score,
	CS_TeamColors, CS_Radio, CS_Beacon, CS_Crosshair, CS_Tips, CS_Canvas
};

var Rx_SystemSettingsHandler S;
var Rx_HUD_CanvasBindings Keys;
var Rx_Jukebox Music;
var array<int> Draft, Baseline, SampleIndices;
var array<string> Resolutions, Samples;
var array<bool> Tracks;
var int Track;
var bool bInitialized, bTesting;
var float Deadline;
var string StatusText;

// CurrentAAType stores a position in Menu.ini ListAA. The post-process enum differs.
// Keep the saved position intact when a new map supplies a fresh effect chain.
static function int SavedAAIndex(Rx_SystemSettingsHandler Settings)
{
	// The original AMD menu exposes MLAA at position 5 in its filtered list.
	if(Settings.CurrentAAType==5 && Settings.bAllowPostprocessMLAA)
		return 9;
	return Settings.CurrentAAType;
}

static function RestorePostProcessAA(Rx_SystemSettingsHandler Settings)
{
	local PostProcessChain Chain;
	local PostProcessEffect Effect;
	local int Index;

	if(Settings==None)
		return;
	Index = SavedAAIndex(Settings);
	// No AA and MSAA use Off. FXAA 1-5 and MLAA occupy engine slots 2-7.
	Index = (Index>=4 && Index<=9) ? Index-2 : 0;
	Chain = class'Engine'.static.GetWorldPostProcessChain();
	if(Chain==None)
		Chain = class'Engine'.static.GetDefaultPostProcessChain();
	if(Chain!=None)
		foreach Chain.Effects(Effect)
			if(UberPostProcessEffect(Effect)!=None)
				UberPostProcessEffect(Effect).PostProcessAAType = EPostProcessAAType(Index);
}

function int ReadRadio(array<int> Values, int Index)
{
	if(Values.Length<=Index)
		return PC.RadioCommandsText.Length;
	return Clamp(Values[Index],0,PC.RadioCommandsText.Length);
}

function Initialize()
{
	local int I;
	local string Current, R;
	local array<string> AllResolutions, AllSamples;

	S = RenxHud.SystemSettingsHandler;
	if(S==None || PC==None || PC.PlayerInput==None)
		return;

	S.PopulateSystemSettings();
	Music = RenxHud.JukeBox;
	if(Music!=None)
	{
		Tracks.Length = Music.JukeBoxList.Length;
		for(I=0; I<Tracks.Length; ++I)
			Tracks[I] = Music.JukeBoxList[I].bSelected;
		Track = Max(0,Music.JukeBoxList.Find('TheSoundCue',Music.CurrentTrack.TheSoundCue));
	}
	if(Keys==None)
		Keys = new class'Rx_HUD_CanvasBindings';
	Keys.Initialize(PC);
	Current = Canvas.SizeX$"x"$Canvas.SizeY;
	AllResolutions = S.GetAvailableResolutions();
	Resolutions.Length = 0;
	foreach AllResolutions(R)
	{
		R = Repl(Repl(Locs(R),Chr(13),"")," ","");
		I = InStr(R,"x");
		if(I>0 && int(Left(R,I))>=640 && int(Mid(R,I+1))>=480)
		{
			R = int(Left(R,I))$"x"$int(Mid(R,I+1));
			if(Resolutions.Find(R)<0)
				Resolutions.AddItem(R);
		}
	}
	// Include non-exclusive sizes used by windowed, wide-screen and SDK clients.
	if(Resolutions.Find(Current)<0)
		Resolutions.AddItem(Current);
	AllSamples = class'Rx_GFxFrontEnd_Settings'.default.ListAA;
	if(AllSamples.Length==0)
		AllSamples.AddItem("No AA");
	Samples.Length = 0;
	SampleIndices.Length = 0;
	for(I=0; I<AllSamples.Length; ++I)
	{
		if(I<5 || I==SavedAAIndex(S) || (RenxHud.GraphicAdapterCheck!=None &&
			((RenxHud.GraphicAdapterCheck.EVendor==V_Nvidia && I<AllSamples.Length-1) ||
			(RenxHud.GraphicAdapterCheck.EVendor==V_AMD && I==AllSamples.Length-1))))
		{
			Samples.AddItem(AllSamples[I]);
			SampleIndices.AddItem(I);
		}
	}
	Draft.Length = CS_MAX+30;
	Draft[CS_Resolution] = Resolutions.Find(Current);
	Draft[CS_Mode] = S.IsFullScreen() ? 0 : (S.IsBorderlessWindowed() ? 2 : 1);
	Draft[CS_Preset] = Clamp(S.GraphicsPresetLevel,0,6);
	Draft[CS_AA] = Max(0,SampleIndices.Find(SavedAAIndex(S)));
	Draft[CS_Filter] = S.TextureFilteringLevel;
	Draft[CS_Gamma] = Round(S.GetGammaSettings()*20);
	Draft[CS_Vsync] = int(S.UseVsync);
	Draft[CS_MSAA] = int(S.bAllowD3D9MSAA);
	Draft[CS_Blur] = int(S.MotionBlur);
	Draft[CS_Lights] = int(S.DynamicLights);
	Draft[CS_Shadows] = int(S.DynamicShadows);
	Draft[CS_Texture] = S.TexturePresetLevel;
	Draft[CS_Detail] = S.DetailMode;
	Draft[CS_Mesh] = 3-S.SkeletalMeshLODBias;
	Draft[CS_Effects] = 3-S.ParticleLODBias;
	Draft[CS_ShadowQuality] = 3-S.ShadowFilterQualityBias;
	Draft[CS_EnvShadows] = int(S.LightEnvironmentShadows);
	Draft[CS_Composite] = int(S.CompositeDynamicLights);
	Draft[CS_Directional] = int(S.DirectionalLightmaps);
	Draft[CS_Projectile] = int(S.GetProjectileLights());
	Draft[CS_Bloom] = int(S.Bloom);
	Draft[CS_Threshold] = Round(S.BloomThresholdLevel*100);
	Draft[CS_DOF] = int(S.DepthOfField);
	Draft[CS_AO] = int(S.AmbientOcclusion);
	Draft[CS_Flares] = int(S.LensFlares);
	Draft[CS_Distortion] = int(S.Distortion);
	Draft[CS_Drop] = int(S.DropParticleDistortion);
	Draft[CS_StaticDecals] = int(S.StaticDecals);
	Draft[CS_DynamicDecals] = int(S.DynamicDecals);
	Draft[CS_SmoothFPS] = int(S.GetEnableSmoothFramerate());
	Draft[CS_Gore] = int(S.GetEnableGore());
	Draft[CS_PhysX] = int(!S.GetDisablePhysXHardwareSupport());
	Draft[CS_FOV] = Round(S.GetFOV());
	Draft[CS_FPS] = Round(S.GetFPSSetting());

	Draft[CS_SFX] = Round(100*S.SFXVolume);
	Draft[CS_Music] = Round(100*S.MusicVolume);
	Draft[CS_Ambient] = Round(100*S.AmbientVolume);
	Draft[CS_Dialogue] = Round(100*S.CharacterVolume);
	Draft[CS_EVA] = Round(100*S.AnnouncerVolume);
	Draft[CS_Hit] = int(S.bHitSounds);
	Draft[CS_Autoplay] = int(S.bAutostartMusic);
	Draft[CS_Kill] = S.GetKillSound();

	Draft[CS_Mouse] = Round(10*S.GetMouseSensitivity());
	Draft[CS_Pad] = Round(PC.PlayerInput.LookRightScale/3.0);
	Draft[CS_Smoothing] = int(S.GetEnableMouseSmoothing());
	Draft[CS_Invert] = int(S.GetInvertYAxis());
	Draft[CS_Hand] = S.GetWeaponHand();
	Draft[CS_Reverse] = int(S.GetToggleTankReverse());
	Draft[CS_ADS] = int(S.GetToggleADS());
	Draft[CS_Crouch] = int(S.GetToggleCrouch());
	Draft[CS_Sprint] = int(S.GetToggleSprint());

	Draft[CS_HUDScale] = Round(S.HUDScale);
	Draft[CS_Tips] = int(RenxHud.ShowBasicTips);
	Draft[CS_Map] = int(S.bMinimap);
	Draft[CS_GameInfo] = int(S.bGameInfo);
	Draft[CS_TeamInfo] = int(S.bTeamInfo);
	Draft[CS_Personal] = int(S.bPersonalInfo);
	Draft[CS_PTScene] = int(S.bDisablePTScene);
	Draft[CS_PT] = int(S.SelectedPTMenu);
	Draft[CS_Score] = int(S.bScorePanel);
	Draft[CS_TeamColors] = int(S.GetNicknamesUseTeamColors());
	Draft[CS_Radio] = S.GetRadioCommand();
	Draft[CS_Beacon] = S.GetBeaconIcon();
	Draft[CS_Crosshair] = S.GetCrosshairColor();
	Draft[CS_Canvas] = int(class'Rx_HUD_Config'.default.bUseCanvasHUD);
	for(I=0; I<10; ++I)
	{
		Draft[CS_MAX+I] = ReadRadio(S.RadioCommandsCtrl,I);
		Draft[CS_MAX+10+I] = ReadRadio(S.RadioCommandsAlt,I);
		Draft[CS_MAX+20+I] = ReadRadio(S.RadioCommandsCtrlAlt,I);
	}
	Baseline = Draft;
	bInitialized = true;
}

function bool Changed(int ID)
{
	return Draft[ID]!=Baseline[ID];
}

function bool AnyChange(int Low, int High)
{
	local int I;
	for(I=Low; I<=High; ++I)
		if(Changed(I))
			return true;
	return false;
}

function bool TracksChanged()
{
	local int I;
	if(Music!=None)
		for(I=0; I<Tracks.Length; ++I)
			if(Tracks[I]!=Music.JukeBoxList[I].bSelected)
				return true;
	return false;
}

function bool Dirty()
{
	return bInitialized && (AnyChange(0,Draft.Length-1) || Keys.bChanged || TracksChanged());
}

function bool DisplayChanged()
{
	return Changed(CS_Resolution) || Changed(CS_Mode);
}

function SetDisplay(int Index, int Mode)
{
	local string Suffix;
	Suffix = Mode==0 ? "f" : (Mode==2 ? "b" : "w");
	PC.ConsoleCommand("setres "$Resolutions[Index]$Suffix);
}

function TestDisplay()
{
	bTesting = true;
	Deadline = PC.WorldInfo.RealTimeSeconds+15;
	SetDisplay(Draft[CS_Resolution],Draft[CS_Mode]);
}

function RevertDisplay()
{
	if(!bTesting)
		return;
	bTesting = false;
	SetDisplay(Baseline[CS_Resolution],Baseline[CS_Mode]);
	Draft[CS_Resolution] = Baseline[CS_Resolution];
	Draft[CS_Mode] = Baseline[CS_Mode];
	StatusText = "Previous display restored.";
}


function string Quality(int Level)
{
	switch(Level)
	{
		case 0: return "Very low";
		case 1: return "Low";
		case 2: return "Medium";
		case 3: return "High";
		case 4: return "Very high";
		case 5: return "Ultra";
	}
	return "Custom";
}

function string Describe(int ID, int Value)
{
	if(ID>=CS_MAX)
	{
		if(Value>=0 && Value<PC.RadioCommandsText.Length)
			return Repl(class'Rx_HUD_CanvasMain'.static.StripMarkup(PC.RadioCommandsText[Value]),"{CONTEXT}","[target]");
		return "None";
	}
	switch(ID)
	{
		case CS_Resolution: return Resolutions[Value];
		case CS_Mode: return Value==0 ? "Fullscreen" : (Value==1 ? "Windowed" : "Borderless");
		case CS_Preset: return Quality(Value-1);
		case CS_AA: return Samples[Value];
		case CS_Filter: case CS_Mesh: case CS_Effects: case CS_ShadowQuality: return Quality(Value+1);
		case CS_Texture: return Quality(Value);
		case CS_Detail: return Value==3 ? "Very high" : Quality(Value+1);
		case CS_Kill:
			switch(Value)
			{
				case 0: return "Boink";
				case 1: return "Modern";
				case 2: return "Commando";
				case 3: return "Black Hand";
				case 4: return "Goat";
			}
			return "Custom";
		case CS_Mouse: return (Value/10)$"."$(Value%10);
		case CS_Hand: return Value==0 ? "Right" : "Left";
		case CS_PT: return Value==0 ? "Scaleform" : "Canvas";
		case CS_Radio: return Value==0 ? "New" : (Value==1 ? "Classic" : "Custom");
		case CS_Beacon: return Value==0 ? "Nuke / Ion" : "Star";
		case CS_Crosshair:
			switch(Value)
			{
				case 1: return "Orange";
				case 2: return "Violet";
				case 3: return "Blue";
				case 4: return "Cyan";
			}
			return "White";
		case CS_Canvas: return Value==0 ? "Scaleform" : "Canvas";
		case CS_FPS: return Value$" FPS";
		case CS_FOV: return string(Value);
	}
	return Value$"%";
}

// Mirror the SDK's SystemSettingsBucket sections for the preview. The engine
// applies the real bucket on commit, including settings outside this menu.
function StagePreset(int Level)
{
	if(Level==0)
		return;
	Draft[CS_AA] = Min(Samples.Length-1,Level<4 ? 0 : (Level==4 ? 3 : 8));
	Draft[CS_Texture] = Min(Level-1,Level==6 ? 4 : 3);
	Draft[CS_Filter] = Min(Level-1,3);
	Draft[CS_Gamma] = 50;
	Draft[CS_Blur] = int(Level>=4);
	Draft[CS_Lights] = int(Level>=3);
	Draft[CS_Shadows] = int(Level>=4);
	Draft[CS_Detail] = 3;
	Draft[CS_Mesh] = Min(3,Level-1);
	Draft[CS_Effects] = Level==4 ? 2 : Draft[CS_Mesh];
	Draft[CS_ShadowQuality] = Draft[CS_Effects];
	Draft[CS_EnvShadows] = int(Level>=3);
	Draft[CS_Composite] = 1;
	Draft[CS_Directional] = int(Level>=2);
	Draft[CS_Bloom] = 1;
	Draft[CS_DOF] = 1;
	Draft[CS_AO] = int(Level==6);
	Draft[CS_Flares] = int(Level>=3);
	Draft[CS_Distortion] = int(Level>=2);
	Draft[CS_Drop] = int(Level==6);
	Draft[CS_StaticDecals] = int(Level>=5);
	Draft[CS_DynamicDecals] = int(Level>=2);
	Draft[CS_SmoothFPS] = int(Level<=3);
	Draft[CS_Gore] = 1;
	Draft[CS_FOV] = 90;
	if(Level==2)
		Draft[CS_FPS] = 45;
}

function Change(int ID, int Value)
{
	if(Value==Draft[ID])
		return;
	StatusText = "";
	Draft[ID] = Value;
	if(ID==CS_Preset)
		StagePreset(Value);
	else if(ID>=CS_AA && ID<=CS_DynamicDecals && ID!=CS_Vsync && ID!=CS_Gamma)
		Draft[CS_Preset] = 0;
	else if(ID==CS_Canvas && Changed(ID))
		StatusText = "HUD and menus switch on the next map load.";
}

// Defaults are staged like any other edit. Preserve display, bindings,
// playlist and renderer, which are independent of quality and input defaults.
function ResetDefaults(int TabIndex)
{
	local int I;
	switch(TabIndex)
	{
		case 0:
			Draft[CS_Preset] = 3;
			StagePreset(3);
			Draft[CS_Vsync] = 0;
			Draft[CS_Threshold] = 50;
			Draft[CS_Projectile] = 1;
			break;
		case 1:
			for(I=CS_SFX; I<=CS_EVA; ++I)
				Draft[I] = 100;
			Draft[CS_Hit] = 1;
			Draft[CS_Autoplay] = 1;
			Draft[CS_Kill] = 0;
			break;
		case 2:
			Draft[CS_Mouse] = 50;
			Draft[CS_Pad] = 100;
			for(I=CS_Smoothing; I<=CS_Sprint; ++I)
				Draft[I] = 0;
			break;
		case 3:
			Draft[CS_HUDScale] = 100;
			Draft[CS_Tips] = 1;
			for(I=CS_Map; I<=CS_Personal; ++I)
				Draft[I] = 1;
			Draft[CS_PTScene] = 0;
			Draft[CS_PT] = 0;
			Draft[CS_Score] = 0;
			Draft[CS_TeamColors] = 1;
			Draft[CS_Radio] = 1;
			Draft[CS_Beacon] = 0;
			Draft[CS_Crosshair] = 0;
			break;
	}
	StatusText = "Defaults ready. Apply to save.";
}

function ApplyVideo()
{
	local bool bApplyPreset;

	if(DisplayChanged())
	{
		S.ResX = Canvas.SizeX;
		S.ResY = Canvas.SizeY;
		S.Fullscreen = Draft[CS_Mode]==0;
		S.SetIsBorderlessWindowEnabled(Draft[CS_Mode]==2);
	}

	bApplyPreset = Changed(CS_Preset) && Draft[CS_Preset]!=0;
	if(bApplyPreset)
		S.SetSettingBucket(byte(Draft[CS_Preset]));
	S.GraphicsPresetLevel = Draft[CS_Preset];
	if(bApplyPreset || Changed(CS_AA))
	{
		S.SetAntiAliasing(Samples[Draft[CS_AA]]);
		S.CurrentAAType = SampleIndices[Draft[CS_AA]];
		RestorePostProcessAA(S);
	}
	if(bApplyPreset || Changed(CS_Filter))
	{
		S.TextureFilteringLevel = Draft[CS_Filter];
		S.SetTextureFiltering(S.TextureFilteringLevel);
	}
	if(bApplyPreset || Changed(CS_Texture))
	{
		S.TexturePresetLevel = Draft[CS_Texture];
		S.SetTextureDetail(S.TexturePresetLevel);
	}
	if(Changed(CS_Gamma)) S.SetGammaSettings(Draft[CS_Gamma]*0.05);
	if(Changed(CS_FPS)) S.SetFPSSetting(Draft[CS_FPS]);
	if(Changed(CS_FOV)) S.SetFOV(Draft[CS_FOV]);
	if(Changed(CS_Vsync)) S.SetUseVsync(Draft[CS_Vsync]!=0);
	if(Changed(CS_MSAA)) S.SetbAllowD3D9MSAA(Draft[CS_MSAA]!=0);
	if(Changed(CS_Gore)) S.SetEnableGore(Draft[CS_Gore]!=0);
	if(Changed(CS_PhysX)) S.SetDisablePhysXHardwareSupport(Draft[CS_PhysX]==0);
	if(Changed(CS_Projectile)) S.SetProjectileLights(Draft[CS_Projectile]!=0);
	if(Changed(CS_Threshold)) S.SetBloomThreshold(Draft[CS_Threshold]*0.01);
	if(Changed(CS_SmoothFPS)) S.SetEnableSmoothFramerate(Draft[CS_SmoothFPS]!=0);
	if(bApplyPreset || Changed(CS_AO)) S.SetAmbientOcclusion(Draft[CS_AO]!=0);
	if(bApplyPreset)
		return;

	if(Changed(CS_Blur)) S.SetMotionBlur(Draft[CS_Blur]!=0);
	if(Changed(CS_Lights)) S.SetDynamicLights(Draft[CS_Lights]!=0);
	if(Changed(CS_Shadows)) S.SetDynamicShadows(Draft[CS_Shadows]!=0);
	if(Changed(CS_Detail)) S.SetDetailMode(Draft[CS_Detail]);
	if(Changed(CS_Mesh)) S.SetSkeletalMeshLODBias(3-Draft[CS_Mesh]);
	if(Changed(CS_Effects)) S.SetParticleLODBias(3-Draft[CS_Effects]);
	if(Changed(CS_ShadowQuality)) S.SetShadowFilterQualityBias(3-Draft[CS_ShadowQuality]);
	if(Changed(CS_EnvShadows)) S.SetLightEnvironmentShadows(Draft[CS_EnvShadows]!=0);
	if(Changed(CS_Composite)) S.SetCompositeDynamicLights(Draft[CS_Composite]!=0);
	if(Changed(CS_Directional)) S.SetDirectionalLightmaps(Draft[CS_Directional]!=0);
	// These two setters are empty in Rx_SystemSettingsHandler.
	if(Changed(CS_Bloom)) PC.ConsoleCommand("SCALE SET Bloom "$(Draft[CS_Bloom]!=0));
	if(Changed(CS_DOF)) PC.ConsoleCommand("SCALE SET DepthOfField "$(Draft[CS_DOF]!=0));
	if(Changed(CS_Flares)) S.SetLensFlares(Draft[CS_Flares]!=0);
	if(Changed(CS_Distortion)) S.SetDistortion(Draft[CS_Distortion]!=0);
	if(Changed(CS_Drop)) S.SetDropParticleDistortion(Draft[CS_Drop]!=0);
	if(Changed(CS_StaticDecals)) S.SetStaticDecals(Draft[CS_StaticDecals]!=0);
	if(Changed(CS_DynamicDecals)) S.SetDynamicDecals(Draft[CS_DynamicDecals]!=0);
}

function ApplyAudio()
{
	local int I;

	if(Changed(CS_SFX)) S.SFXVolume = Draft[CS_SFX]*0.01;
	if(Changed(CS_Music)) S.MusicVolume = Draft[CS_Music]*0.01;
	if(Changed(CS_Ambient)) S.AmbientVolume = Draft[CS_Ambient]*0.01;
	if(Changed(CS_Dialogue)) S.CharacterVolume = Draft[CS_Dialogue]*0.01;
	if(Changed(CS_EVA)) S.AnnouncerVolume = Draft[CS_EVA]*0.01;
	S.bHitSounds = Draft[CS_Hit]!=0;
	S.bAutostartMusic = Draft[CS_Autoplay]!=0;
	S.KillSoundPreference = Draft[CS_Kill];
	class'Rx_HUD_CanvasFrontEnd'.static.RestoreVolumes(PC,S);
	PC.ReloadHitSoundSettings();
	if(TracksChanged())
	{
		for(I=0; I<Tracks.Length; ++I)
			Music.JukeBoxList[I].bSelected = Tracks[I];
		Music.SaveConfig();
		Music.ShuffleTracks();
	}
}

function ApplyInput()
{
	if(Changed(CS_Mouse)) S.SetMouseSensitivity(Draft[CS_Mouse]*0.1);
	if(Changed(CS_Pad))
	{
		PC.PlayerInput.LookRightScale = Draft[CS_Pad]*3;
		PC.PlayerInput.LookUpScale = Draft[CS_Pad]*-2.5;
		PC.PlayerInput.SaveConfig();
	}
	if(Changed(CS_Smoothing)) S.SetEnableMouseSmoothing(Draft[CS_Smoothing]!=0);
	if(Changed(CS_Invert)) S.SetInvertYAxis(Draft[CS_Invert]!=0);
	if(Changed(CS_Hand)) S.SetWeaponHand(Draft[CS_Hand]);
	if(Changed(CS_Reverse)) S.SetToggleTankReverse(Draft[CS_Reverse]!=0);
	if(Changed(CS_ADS)) S.SetToggleADS(Draft[CS_ADS]!=0);
	if(Changed(CS_Crouch)) S.SetToggleCrouch(Draft[CS_Crouch]!=0);
	if(Changed(CS_Sprint)) S.SetToggleSprint(Draft[CS_Sprint]!=0);
	Keys.Save();
}

function ApplyInterface()
{
	local int I;

	if(Changed(CS_HUDScale)) S.HUDScale = Draft[CS_HUDScale];
	if(Changed(CS_Tips))
	{
		RenxHud.ShowBasicTips = Draft[CS_Tips]!=0;
		RenxHud.SaveConfig();
	}
	S.bMinimap = Draft[CS_Map]!=0;
	S.bGameInfo = Draft[CS_GameInfo]!=0;
	S.bTeamInfo = Draft[CS_TeamInfo]!=0;
	S.bPersonalInfo = Draft[CS_Personal]!=0;
	S.bDisablePTScene = Draft[CS_PTScene]!=0;
	S.SelectedPTMenu = Draft[CS_PT]!=0;
	S.bScorePanel = Draft[CS_Score]!=0;
	RenxHud.bShowScorePanel = S.bScorePanel;
	if(Changed(CS_TeamColors)) S.SetNicknamesUseTeamColors(Draft[CS_TeamColors]!=0);
	if(Changed(CS_Beacon)) S.SetBeaconIcon(Draft[CS_Beacon]);
	if(Changed(CS_Crosshair)) S.SetCrosshairColor(Draft[CS_Crosshair]);
	if(Changed(CS_Radio) || AnyChange(CS_MAX,Draft.Length-1))
	{
		S.RadioCommand = Draft[CS_Radio];
		for(I=0; I<10; ++I)
		{
			S.RadioCommandsCtrl[I] = Draft[CS_MAX+I];
			S.RadioCommandsAlt[I] = Draft[CS_MAX+10+I];
			S.RadioCommandsCtrlAlt[I] = Draft[CS_MAX+20+I];
		}
		RenxHud.UpdateRadioCommandList();
	}
	if(Changed(CS_Canvas))
		class'Rx_HUD_Config'.static.SelectCanvas(Draft[CS_Canvas]!=0);
}

function Commit()
{
	bTesting = false;
	if(AnyChange(CS_Resolution,CS_FPS))
		ApplyVideo();
	if(AnyChange(CS_SFX,CS_Kill) || TracksChanged())
		ApplyAudio();
	if(AnyChange(CS_Mouse,CS_Sprint) || Keys.bChanged)
		ApplyInput();
	if(AnyChange(CS_HUDScale,Draft.Length-1))
		ApplyInterface();
	S.SaveConfig();
	StatusText = Changed(CS_Canvas) ? "Saved. Renderer changes on the next map load." : "Settings saved.";
	Baseline = Draft;
}
