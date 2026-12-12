/** Canvas front end. The live menu map supplies its own scene and soundtrack. */
class Rx_HUD_CanvasFrontEnd extends Rx_HUD_CanvasView dependsOn(PlayerController);

enum EFrontEndPage
{
	FEP_Home, FEP_Skirmish, FEP_Multiplayer, FEP_Settings, FEP_Extras, FEP_Exit
};

var EFrontEndPage Page, AfterSettings;
var int Highlighted, CreditOffset;
var EFrontEndPage HoverPage;
var float StartedAt, DownloadFraction;
var Texture2D Logo;
var Rx_Game Game;
var Rx_HUD_CanvasSettings SettingsMenu;
var Rx_HUD_CanvasMultiplayer Browser;
var Rx_HUD_CanvasSkirmish Skirmish;
var name Prompt;
var string AlertTitle, AlertText;
var bool bInitialized, bConfirm, bNavigation, bVersionChecked;

const CreditRows=15;

function Initialize()
{
	local UIDataStore_Registry Registry;
	local Rx_SystemSettingsHandler System;
	local Rx_PlayerInput InputDevice;

	Game = Rx_Game(PC.WorldInfo.Game);
	if(Game==None)
		return;
	bInitialized = true;
	StartedAt = PC.WorldInfo.RealTimeSeconds;
	InputDevice = Rx_PlayerInput(PC.PlayerInput);
	if(InputDevice != None)
		InputDevice.CenterCursor();
	Registry = UIDataStore_Registry(class'UIRoot'.static.StaticResolveDataStore('Registry'));
	if(Registry!=None)
	{
		Registry.GetData("FrontEndError_Message",AlertText);
		Registry.GetData("FrontEndError_Title",AlertTitle);
		if(AlertTitle!="" || AlertText!="")
		{
			Prompt = 'Alert';
			Registry.SetData("FrontEndError_Message","");
			Registry.SetData("FrontEndError_Title","");
		}
	}
	System = RenxHud.SystemSettingsHandler;
	if(System!=None)
	{
		class'Rx_HUD_CanvasSettingsData'.static.RestorePostProcessAA(System);
		System.SetGammaSettings(System.GetGammaSettings());
		System.SetFOV(System.DefaultFOV);
		System.SetAmbientOcclusion(System.AmbientOcclusion);
		System.SetEnableSmoothFramerate(System.GetEnableSmoothFramerate());
		System.SetBloomThreshold(System.BloomThresholdLevel);
		RestoreVolumes(PC,System);
	}
	// The SDK menu map has no configured per-map jukebox.
	if(RenxHud.JukeBox==None)
	{
		RenxHud.JukeBox = new class'Rx_JukeBox';
		RenxHud.JukeBox.Init();
		if(RenxHud.JukeBox.MusicComp!=None)
		{
			PC.WorldInfo.MusicComp = RenxHud.JukeBox.MusicComp;
			PC.WorldInfo.MusicComp.OnAudioFinished = RenxHud.MusicPlayerOnAudioFinished;
			if(PC.WorldInfo.MusicComp.IsPlaying())
			{
				RenxHud.JukeBox.CurrentTrack.TheSoundCue = PC.WorldInfo.MusicComp.SoundCue;
				RenxHud.JukeBox.CurrentTrack.TrackName = "Main Menu";
			}
		}
	}
}

static function RestoreVolumes(Rx_Controller OwnerPC, Rx_SystemSettingsHandler System)
{
	OwnerPC.SetAudioGroupVolume('UI',System.UIVolume);
	OwnerPC.SetAudioGroupVolume('Item',System.ItemVolume);
	OwnerPC.SetAudioGroupVolume('Vehicle',System.VehicleVolume);
	OwnerPC.SetAudioGroupVolume('Weapon',System.WeaponVolume);
	OwnerPC.SetAudioGroupVolume('SFX',System.SFXVolume);
	OwnerPC.SetAudioGroupVolume('Character',System.CharacterVolume);
	OwnerPC.SetAudioGroupVolume('Music',System.MusicVolume);
	OwnerPC.SetAudioGroupVolume('Announcer',System.AnnouncerVolume);
	OwnerPC.SetAudioGroupVolume('MovieVoice',System.MovieVoiceVolume);
	OwnerPC.SetAudioGroupVolume('WeaponBulletEffects',System.WeaponBulletEffectsVolume);
	OwnerPC.SetAudioGroupVolume('OptionVoice',System.OptionVoiceVolume);
	OwnerPC.SetAudioGroupVolume('MovieEffects',System.MovieEffectsVolume);
	OwnerPC.SetAudioGroupVolume('Ambient',System.AmbientVolume);
	OwnerPC.SetAudioGroupVolume('UnGrouped',System.UnGroupedVolume);
	OwnerPC.SetAudioGroupVolume('Voice',System.CharacterVolume);
}

function Update(float DeltaTime, Rx_HUD HUD)
{
	Super.Update(DeltaTime,HUD);
	if(Canvas==None || PC==None)
		return;
	if(!bInitialized)
		Initialize();
	if(!bVersionChecked && Game!=None && Game.VQueryHandler!=None &&
		!Game.VQueryHandler.bIsBusy && Prompt=='None')
	{
		bVersionChecked = true;
		if(Game.VQueryHandler.MasterVersionURL!="" && Game.GameVersionNumber!=0 &&
			Game.VQueryHandler.QueryedVersionNumber!=0 && Game.GameVersionNumber!=Game.VQueryHandler.QueryedVersionNumber)
		{
			Prompt = 'Alert';
			AlertTitle = "GAME OUT OF DATE";
			AlertText = "Run the Renegade X launcher to update "$Game.GameVersion$" to "$Game.VQueryHandler.QueryedVersionName$".";
		}
	}
	switch(Page)
	{
		case FEP_Skirmish:
			if(Skirmish==None)
				Skirmish = new class'Rx_HUD_CanvasSkirmish';
			Skirmish.Update(DeltaTime,HUD);
			break;
		case FEP_Settings:
			if(SettingsMenu==None)
				SettingsMenu = new class'Rx_HUD_CanvasSettings';
			SettingsMenu.Update(DeltaTime,HUD);
			break;
		case FEP_Multiplayer:
			if(Browser==None)
				Browser = new class'Rx_HUD_CanvasMultiplayer';
			Browser.Update(DeltaTime,HUD);
			break;
	}
}

// UDK localizes the surrounding size and completion text. Parse only the
// number before the percent sign and preserve the full message for the user.
static function float ReadPercent(string Body)
{
	local int I, End;
	local string Ch, Value;
	End = InStr(Body,"%",true);
	if(End<1)
		return -1;
	while(End>0 && Mid(Body,End-1,1)==" ")
		--End;
	for(I=End-1; I>=0; --I)
	{
		Ch = Mid(Body,I,1);
		if(InStr("0123456789.,",Ch)<0)
			break;
	}
	if(I+1>=End)
		return -1;
	Value = Repl(Mid(Body,I+1,End-I-1),",",".");
	return FClamp(float(Value)*0.01,0,1);
}

function SetProgress(EProgressMessageType MessageType, string Title, string Body)
{
	if(MessageType==PMT_Clear || Title=="Success")
	{
		if(Prompt=='Download')
			Prompt = 'None';
	}
	else if(MessageType==PMT_DownloadProgress)
	{
		Prompt = 'Download';
		AlertTitle = Title=="" ? "DOWNLOADING" : Title;
		AlertText = Body;
		DownloadFraction = ReadPercent(Body);
	}
}

function Nav(EFrontEndPage Item, string Title, float X, float W)
{
	if(Navigation(Item,Title,X,32,W,Page==Item,bNavigation && Highlighted==Item))
		HoverPage=Item;
}

function Draw()
{
	local string Subtitle;
	local float FadeAmount;
	local EFrontEndPage DetailPage;

	if(!bInitialized || PC==None || Canvas==None)
		return;
	BeginView();
	FadeAmount = FClamp((PC.WorldInfo.RealTimeSeconds-StartedAt)*4,0,1);
	Picture(Logo,-1,8,322,92,false,FadeAmount);
	HoverPage=FEP_Home;
	Rect(643,72,681,1,MakeColor(202,228,239,85));
	Nav(FEP_Skirmish,"SKIRMISH",643,140);
	Nav(FEP_Multiplayer,"MULTIPLAYER",783,176);
	Nav(FEP_Settings,"SETTINGS",959,145);
	Nav(FEP_Extras,"EXTRAS",1104,120);
	Nav(FEP_Exit,"EXIT",1224,100);

	Label(Game.GameVersion,37,711,480,19,Ink);
	if(PC.PlayerReplicationInfo!=None)
		Label(Caps(PC.PlayerReplicationInfo.PlayerName),790,711,534,19,Ink,2);
	switch(Page)
	{
		case FEP_Skirmish: Skirmish.Render(); break;
		case FEP_Multiplayer: Browser.Render(); break;
		case FEP_Settings: SettingsMenu.Render(); break;
		case FEP_Extras: DrawCredits(); break;
	}

	DetailPage=Page;
	if(Page==FEP_Home)
		DetailPage=bNavigation ? EFrontEndPage(Highlighted) : HoverPage;
	switch(DetailPage)
	{
		case FEP_Skirmish: Subtitle="Set up an offline match against bots"; break;
		case FEP_Multiplayer: Subtitle="Find a server or host a LAN match"; break;
		case FEP_Settings: Subtitle="Video, audio, controls and interface"; break;
		case FEP_Extras: Subtitle="Meet the development team"; break;
		case FEP_Exit: Subtitle="Quit Renegade X"; break;
	}
	if(Subtitle!="")
		Label(Subtitle,620,81,704,18,Ink,2);
	switch(Prompt)
	{
		case 'Exit': Dialog("EXIT GAME","Quit Renegade X and return to the desktop?", "EXIT","CANCEL",bConfirm); break;
		case 'Download': Dialog(AlertTitle,AlertText,"CANCEL","",true,"",false,DownloadFraction); break;
		case 'Alert': Dialog(AlertTitle,AlertText,"OK"); break;
	}
	DrawCursor();
}

function DrawCredits()
{
	local int I, Count;
	local string Line;
	Count = class'Rx_GFxFrontEnd_Extras'.default.CreditContent.Length;
	CreditOffset = Clamp(CreditOffset,0,Max(0,Count-CreditRows));
	Panel(267,147,832,519);
	Label("RENEGADE X    /    TOTEM ARTS",286,166,794,36,Ink,1);
	for(I=0; I<CreditRows && I+CreditOffset<Count; ++I)
	{
		Line = class'Rx_GFxFrontEnd_Extras'.default.CreditContent[I+CreditOffset];
		Label(Line,303,212+26*I,750,25,InStr(Line,"[")>=0 ? SelectedInk : Bright,1);
	}
	ScrollBar(1072,212,390,Count,CreditRows,CreditOffset);
	Region('Scroll',0,1064,212,23,390);
	Button('Web',0,"TOTEMARTS.GAMES",293,614,245,36);
	Button('Back',0,"BACK",942,614,129,36);
}

function LeavePage()
{
	if(Page==FEP_Skirmish && Skirmish!=None)
	{
		Skirmish.Dismiss();
		Skirmish.SaveSelection();
	}
	if(Page==FEP_Multiplayer && Browser!=None)
	{
		Browser.Leave();
		Browser = None;
	}
	if(SettingsMenu!=None)
	{
		SettingsMenu.Shutdown();
		SettingsMenu = None;
	}
}

function SelectPage(EFrontEndPage Choice)
{
	AfterSettings = FEP_Home;
	if(Choice==FEP_Exit)
	{
		if(Page==FEP_Settings)
		{
			LeavePage();
			Page = FEP_Home;
		}
		bConfirm = false;
		Prompt = 'Exit';
		return;
	}
	if(Choice==Page)
		Choice = FEP_Home;
	LeavePage();
	Page = Choice;
	if(Page!=FEP_Home)
		Highlighted = Page;
	bNavigation = false;
	Controls.Length = 0;
}

function Confirm(bool bAccept)
{
	if(Prompt=='Exit' && bAccept)
	{
		LeavePage();
		PC.ConsoleCommand("quit");
	}
	else if(Prompt=='Download')
		PC.ConsoleCommand("cancel");
	Prompt = 'None';
}

function OnKeyPress(name Key)
{
	if(PC==None)
		return;
	if(Prompt!='None')
	{
		if(Key=='Escape')
			Confirm(false);
		else if(Key=='Enter')
			Confirm(bConfirm);
		else if(Key=='Left' || Key=='Right' || Key=='Tab')
			bConfirm = !bConfirm;
		return;
	}
	if(Page==FEP_Skirmish && Skirmish!=None && Skirmish.HandleKey(Key))
		return;
	if(Page==FEP_Settings && SettingsMenu!=None)
	{
		if(!SettingsMenu.bDiscard)
			AfterSettings = FEP_Home;
		if(!SettingsMenu.HandleKey(Key))
			SelectPage(AfterSettings);
		return;
	}
	if(Page==FEP_Multiplayer && Browser!=None && Browser.HandleKey(Key))
		return;
	if(Key=='Escape')
		SelectPage(Page==FEP_Home ? FEP_Exit : FEP_Home);
	else if(Page==FEP_Extras)
	{
		switch(Key)
		{
			case 'Up': case 'MouseScrollUp': CreditOffset-=2; break;
			case 'Down': case 'MouseScrollDown': CreditOffset+=2; break;
			case 'PageUp': CreditOffset-=CreditRows; break;
			case 'PageDown': CreditOffset+=CreditRows; break;
			case 'Home': CreditOffset=0; break;
			case 'End': CreditOffset=class'Rx_GFxFrontEnd_Extras'.default.CreditContent.Length; break;
			case 'Enter': SelectPage(FEP_Home); break;
		}
	}
	else if(Key=='Enter' || Key=='SpaceBar')
		SelectPage(EFrontEndPage(Highlighted));
	else if(Key=='Left' || Key=='Right' || Key=='Up' || Key=='Down' || Key=='Tab')
	{
		bNavigation = true;
		Highlighted = (Highlighted+((Key=='Left' || Key=='Up') ? 3 : 5))%5+1;
	}
}

function HandleChar(string Ch)
{
	if(Prompt!='None')
		return;
	if(Page==FEP_Multiplayer && Browser!=None)
		Browser.HandleChar(Ch);
}

function PointerReleased()
{
	if(SettingsMenu!=None)
		SettingsMenu.bPointerDown = false;
	if(Skirmish!=None)
		Skirmish.bPointerDown = false;
	if(Browser!=None && Browser.HostMenu!=None)
		Browser.HostMenu.bPointerDown = false;
}

function checkForLeftClick(int MouseX, int MouseY)
{
	local name Action;
	local int Index;
	Pick(MouseX,MouseY,Action,Index);
	bNavigation = false;
	if(Prompt!='None')
	{
		if(Action=='Accept' || Action=='Cancel')
			Confirm(Action=='Accept');
		return;
	}
	if(Page==FEP_Settings && SettingsMenu!=None)
	{
		if(!SettingsMenu.bDiscard)
			AfterSettings = FEP_Home;
		if(!SettingsMenu.IsModal() && Action=='Nav')
		{
			AfterSettings = EFrontEndPage(Index);
			if(SettingsMenu.CloseRequested())
				SelectPage(AfterSettings);
		}
		else if(!SettingsMenu.Click(MouseX,MouseY))
			SelectPage(AfterSettings);
		return;
	}
	if(Page==FEP_Multiplayer && Browser!=None && Browser.IsModal())
	{
		Browser.Click(MouseX,MouseY);
		return;
	}
	if(Page==FEP_Skirmish && Skirmish!=None && Skirmish.PopupID>=0)
	{
		Skirmish.Click(MouseX,MouseY);
		return;
	}
	switch(Action)
	{
		case 'Nav': SelectPage(EFrontEndPage(Index)); return;
		case 'Back': SelectPage(FEP_Home); return;
		case 'Web': class'Engine'.static.LaunchURL("https://totemarts.games/"); return;
		case 'Scroll':
			CreditOffset = ScrollPosition(Action,class'Rx_GFxFrontEnd_Extras'.default.CreditContent.Length,CreditRows);
			return;
	}
	if(Page==FEP_Skirmish && Skirmish!=None && !Skirmish.Click(MouseX,MouseY))
		SelectPage(FEP_Home);
	if(Page==FEP_Multiplayer && Browser!=None && !Browser.Click(MouseX,MouseY))
		SelectPage(FEP_Home);

}

defaultproperties
{
	Highlighted=1
	Logo=Texture2D'RenXResources.RenXLogo'
}
