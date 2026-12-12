/** Shared by the Canvas front end and the in-game pause menu. */
class Rx_HUD_CanvasSettings extends Rx_HUD_CanvasSettingsData;

var int TabIndex, VideoPage, RadioPage, FirstTrack;
var bool bDiscard, bAccept;

function Update(float DeltaTime, Rx_HUD HUD)
{
	Super.Update(DeltaTime,HUD);
	if(!bInitialized && PC!=None && Canvas!=None)
		Initialize();
	if(bTesting && PC.WorldInfo.RealTimeSeconds>=Deadline)
		RevertDisplay();
	if(Keys!=None)
		Keys.Update(DeltaTime,HUD);
}

function bool Capturing()
{
	return Keys!=None && Keys.bCapturing;
}

function bool BindingDialog()
{
	return Keys!=None && (Keys.bCapturing || Keys.Conflict!='None');
}

function bool IsModal()
{
	return bTesting || bDiscard || BindingDialog() || PopupID>=0;
}

function Shutdown()
{
	RevertDisplay();
	Dismiss();
	bInitialized = false;
}

function SwitchTab(int Index)
{
	TabIndex = (Index+4)%4;
	bRightColumn = false;
	Dismiss();
	switch(TabIndex)
	{
		case 0: FocusID=CS_Resolution; break;
		case 1: FocusID=CS_SFX; break;
		case 2: FocusID=CS_Mouse; break;
		case 3: FocusID=CS_HUDScale; break;
	}
}

function CyclePage(int Delta)
{
	if(TabIndex==0)
	{
		VideoPage = Clamp(VideoPage+Delta,0,2);
		if(VideoPage==0)
			FocusID = CS_Blur;
		else if(VideoPage==1)
			FocusID = CS_EnvShadows;
		else
			FocusID = CS_Distortion;
	}
	if(TabIndex==3)
	{
		RadioPage = Clamp(RadioPage+Delta,0,2);
		FocusID = CS_Radio;
		if(Draft[CS_Radio]==2)
			FocusID = CS_MAX+RadioPage*10;
	}
}

function Pager(int Index, string Title)
{
	Label(Title,692,205,349,25,Ink);
	Button('Prev',0,"PREV",1044,203,91,28,false,Index==0,true);
	Button('Next',0,"NEXT",1136,203,91,28,false,Index==2,true);
}

function Option(int ID, string Title, float Row, optional int Maximum=1,
	optional ECanvasFieldKind Kind=CFK_Check, optional int Minimum=0, optional bool bAdvanced)
{
	local float X, W;
	X = bAdvanced ? 691 : 145;
	W = bAdvanced ? 536 : (TabIndex==2 ? 445 : 477);
	Field(ID,Title,Draft[ID],Minimum,Maximum,Kind,X,246+Row*(TabIndex==2 ? 34 : 37),W,32);
}

function Video()
{
	Label("[ BASIC VIDEO SETTINGS ]",140,205,477,25,Ink,1);
	Option(CS_Resolution,"Screen resolution",0,Resolutions.Length-1,CFK_List);
	Option(CS_Mode,"Screen mode",1,2,CFK_List);
	Option(CS_Preset,"Graphics preset",2,6,CFK_List);
	Option(CS_AA,"Anti-aliasing",3,Samples.Length-1,CFK_List);
	Option(CS_Filter,"Texture filtering",4,3,CFK_List);
	Option(CS_Gamma,"Brightness",5.5,100,CFK_Range,10);
	Option(CS_Vsync,"V-Sync",6.5);
	Option(CS_MSAA,"Allow D3D9 MSAA",7.5);

	Pager(VideoPage,"[ ADVANCED VIDEO ]  "$(VideoPage+1)$" / 3");
	switch(VideoPage)
	{
		case 0:
			Option(CS_Blur,"Motion blur",0,,,,true);
			Option(CS_Lights,"Dynamic lights",1,,,,true);
			Option(CS_Shadows,"Dynamic shadows",2,,,,true);
			Option(CS_Texture,"Texture detail",3.5,4,CFK_List,,true);
			Option(CS_Detail,"Detail level",4.5,3,CFK_List,,true);
			Option(CS_Mesh,"Mesh LOD",5.5,3,CFK_List,,true);
			Option(CS_Effects,"Effects LOD",6.5,3,CFK_List,,true);
			Option(CS_ShadowQuality,"Shadow quality",7.5,3,CFK_List,,true);
			break;
		case 1:
			Option(CS_EnvShadows,"Light environment shadows",0,,,,true);
			Option(CS_Composite,"Composite dynamic lights",1,,,,true);
			Option(CS_Directional,"Directional lightmaps",2,,,,true);
			Option(CS_Projectile,"Projectile lights",3,,,,true);
			Option(CS_Bloom,"Bloom",4,,,,true);
			Option(CS_Threshold,"Bloom intensity",5,100,CFK_Range,,true);
			Option(CS_DOF,"Depth of field",6,,,,true);
			Option(CS_AO,"Ambient occlusion",7,,,,true);
			Option(CS_Flares,"Lens flares",8,,,,true);
			break;
		case 2:
			Option(CS_Distortion,"Distortion",0,,,,true);
			Option(CS_Drop,"Drop particle distortion",1,,,,true);
			Option(CS_StaticDecals,"Static decals",2,,,,true);
			Option(CS_DynamicDecals,"Dynamic decals",3,,,,true);
			Option(CS_Gore,"Gore",4,,,,true);
			Option(CS_FOV,"Field of view",5.5,120,CFK_Range,60,true);
			Option(CS_SmoothFPS,"Frame rate smoothing",6.5,,,,true);
			Option(CS_FPS,"Frame rate limit",7.5,300,CFK_Range,30,true);
			Option(CS_PhysX,"Hardware PhysX (restart)",8.5,,,,true);
			break;
	}
	Label("Page Up / Down changes the advanced settings page.",149,580,470,22,Dim);
}

function Audio()
{
	local int I, Row;
	local float Y;
	local bool bSilent, bActive;
	local string Current;

	Label("[ AUDIO SETTINGS ]",140,205,477,25,Ink,1);
	Option(CS_SFX,"Sound effects",0,100,CFK_Range);
	Option(CS_Music,"Music",1,100,CFK_Range);
	Option(CS_Ambient,"Ambience",2,100,CFK_Range);
	Option(CS_Dialogue,"Character voices",3,100,CFK_Range);
	Option(CS_EVA,"Announcer",4,100,CFK_Range);
	Option(CS_Hit,"Hit sounds",5.5);
	Option(CS_Autoplay,"Play music at start",6.5);
	Option(CS_Kill,"Kill sound",7.5,5,CFK_List);
	Button('Preview',0,"PREVIEW SOUND",393,568,229,30,false,class'Engine'.static.GetAudioDevice()==None,true);

	Label("[ JUKEBOX ]",690,205,147,25,Ink);
	if(Music==None || Tracks.Length==0)
	{
		Label("No tracks on this map",691,246,530,25,Dim);
		return;
	}
	bSilent = Music.MusicComp==None;
	Current = bSilent ? "Audio disabled" : "Stopped";
	if(!bSilent && Music.MusicComp.IsPlaying())
		Current = Music.CurrentTrack.TrackName;
	Label(Current,842,205,383,25,Bright,2);
	FirstTrack = Clamp(FirstTrack,0,Max(0,Tracks.Length-11));
	for(I=0; I<11 && I+FirstTrack<Tracks.Length; ++I)
	{
		Row = I+FirstTrack;
		Y = 239+28*I;
		bActive = Region('Track',Row,690,Y,479,27);
		if(bActive || (bRightColumn && Track==Row))
			Rect(690,Y,524,27,Highlight);
		Label(Row+1,696,Y+1,32,23,Dim,2);
		Label(Music.JukeBoxList[Row].TrackName,745,Y+1,417,23,Track==Row ? Bright : Ink);
		if(Region('Include',Row,1170,Y,44,27))
			Rect(1170,Y,44,27,Highlight);
		Label(Tracks[Row] ? "[ X ]" : "[    ]",1170,Y+1,44,23,Ink,1);
	}
	ScrollBar(1220,239,308,Tracks.Length,11,FirstTrack);
	Region('Scroll',0,1215,239,24,308);
	Button('MusicPrev',0,"PREV",690,563,92,31,false,bSilent,true);
	Button('Play',0,"PLAY",783,563,94,31,false,bSilent,true);
	Button('Stop',0,"STOP",878,563,90,31,false,bSilent,true);
	Button('MusicNext',0,"NEXT",969,563,91,31,false,bSilent,true);
	Button('Shuffle',0,"SHUFFLE",1061,563,166,31,Music.bShuffled,bSilent,true);
}

function InputOptions()
{
	Label("[ INPUT SETTINGS ]",142,205,445,25,Ink,1);
	Option(CS_Mouse,"Mouse sensitivity",0,200,CFK_Range,1);
	Option(CS_Pad,"Gamepad sensitivity",1,200,CFK_Range,1);
	Option(CS_Smoothing,"Mouse smoothing",2);
	Option(CS_Invert,"Invert Y axis",3);
	Option(CS_Hand,"Weapon hand",4.5,1,CFK_List);
	Option(CS_Reverse,"Invert tank reverse",5.5);
	Option(CS_ADS,"Toggle aim",6.5);
	Option(CS_Crouch,"Toggle crouch",7.5);
	Option(CS_Sprint,"Toggle sprint",8.5);
	Label("PgDn / RB to edit bindings. Esc / B to return.",147,582,447,22,Dim);
}

function InterfaceOptions()
{
	local int I, ID;
	local string Prefix;

	Label("[ INTERFACE ]",140,197,477,24,Ink,1);
	Field(CS_HUDScale,"HUD scale",Draft[CS_HUDScale],75,125,CFK_Range,145,225,477,26);
	Field(CS_Map,"Minimap",Draft[CS_Map],0,1,CFK_Check,145,252,477,26);
	Field(CS_GameInfo,"Game information",Draft[CS_GameInfo],0,1,CFK_Check,145,279,477,26);
	Field(CS_TeamInfo,"Team information",Draft[CS_TeamInfo],0,1,CFK_Check,145,306,477,26);
	Field(CS_Personal,"Personal information",Draft[CS_Personal],0,1,CFK_Check,145,333,477,26);
	Field(CS_Tips,"Basic tips",Draft[CS_Tips],0,1,CFK_Check,145,360,477,26);
	Field(CS_Score,"Score panel",Draft[CS_Score],0,1,CFK_Check,145,387,477,26);
	Field(CS_TeamColors,"Team name colours",Draft[CS_TeamColors],0,1,CFK_Check,145,414,477,26);
	Field(CS_PTScene,"Disable terminal scene",Draft[CS_PTScene],0,1,CFK_Check,145,441,477,26);
	Field(CS_PT,"Purchase terminal",Draft[CS_PT],0,1,CFK_List,145,468,477,26);
	Field(CS_Beacon,"Beacon icon",Draft[CS_Beacon],0,1,CFK_List,145,495,477,26);
	Field(CS_Crosshair,"Crosshair colour",Draft[CS_Crosshair],0,4,CFK_List,145,522,477,26);
	Field(CS_Radio,"Radio commands",Draft[CS_Radio],0,2,CFK_List,145,549,477,26);
	Field(CS_Canvas,"HUD and menus",Draft[CS_Canvas],0,1,CFK_List,145,576,477,26);

	Prefix = RadioPage==0 ? "Ctrl" : (RadioPage==1 ? "Alt" : "Ctrl + Alt");
	Pager(RadioPage,"[ CUSTOM RADIO ]  "$Caps(Prefix));
	for(I=0; I<10; ++I)
	{
		ID = CS_MAX+RadioPage*10+I;
		Field(ID,Prefix$" + "$((I+1)%10),Draft[ID],0,PC.RadioCommandsText.Length,CFK_List,
			690,245+I*33,537,30,0.31,Draft[CS_Radio]!=2);
	}
	Label(Draft[CS_Radio]==2 ? "Page Up / Down changes the modifier." : "Select Custom under Radio commands to edit.",695,579,532,22,Dim);
}

function Render()
{
	local string Hint;
	local bool bDirty;
	BeginView();
	Panel(110,184,1146,477);
	if(!bInitialized)
	{
		Label("Waiting for player settings...",140,369,1086,30,Ink,1);
		return;
	}
	Button('Tab',0,"VIDEO",118,144,149,33,TabIndex==0);
	Button('Tab',1,"AUDIO",268,144,149,33,TabIndex==1);
	Button('Tab',2,"INPUT",418,144,149,33,TabIndex==2);
	Button('Tab',3,"INTERFACE",568,144,153,33,TabIndex==3);
	Rect(TabIndex==2 ? 608 : 655,205,1,396,Border);
	switch(TabIndex)
	{
		case 0: Video(); break;
		case 1: Audio(); break;
		case 2: InputOptions(); break;
		case 3: InterfaceOptions(); break;
	}
	Drag();
	bDirty = Dirty();
	Hint = (Keys.bChanged && !Changed(CS_Canvas)) ? "" : StatusText;
	if(Hint=="")
	{
		if(bDirty)
			Hint = "Unsaved changes. F10 / Start to apply. Tab / Y to switch panels.";
		else if(TabIndex==1 && Tracks.Length>0)
			Hint = bRightColumn ? "Enter / A to play. Space / X to include. Esc / B to return." : "PgDn / RB for jukebox. Tab / Y to switch panels.";
		else
			Hint = "Tab / Y to switch panels. Esc / B to go back.";
	}
	Rect(124,612,1118,1,Border);
	Label(Hint,140,624,625,23,Dim);
	Button('Defaults',0,"DEFAULTS",775,620,149,33);
	Button('Back',0,"BACK",942,620,150,33);
	Button('Apply',0,"APPLY",1093,620,150,33,false,!bDirty);
	if(TabIndex==2)
	{
		Keys.bFocused = bRightColumn;
		Keys.Render();
	}
	RenderPopup();
	if(bTesting)
		Dialog("KEEP DISPLAY SETTINGS?","Restoring your previous display in "$
			Max(0,int(Deadline-PC.WorldInfo.RealTimeSeconds+0.99))$" seconds.","KEEP","REVERT",bAccept);
	else if(bDiscard)
		Dialog("DISCARD CHANGES?","Leave settings without saving your changes?","DISCARD","CANCEL",bAccept);
}

function Apply()
{
	if(!Dirty())
		return;
	Dismiss();
	if(DisplayChanged())
	{
		bAccept = false;
		TestDisplay();
	}
	else
		Commit();
}

function bool CloseRequested()
{
	if(!Dirty())
		return true;
	bDiscard = true;
	bAccept = false;
	Dismiss();
	return false;
}

function bool Confirm(bool bResult)
{
	if(bTesting)
	{
		if(bResult)
			Commit();
		else
			RevertDisplay();
		return true;
	}
	bDiscard = false;
	return !bResult;
}

function SelectTrack(int Index)
{
	Track = Clamp(Index,0,Max(0,Tracks.Length-1));
	FirstTrack = Clamp(FirstTrack,Max(0,Track-10),Track);
}

function Playback(name Action)
{
	local int I, Direction, Index;

	if(Music==None || Music.MusicComp==None || Tracks.Length==0)
		return;
	switch(Action)
	{
		case 'Stop': Music.Stop(); return;
		case 'Play': Music.PlayTrack(Track); return;
		case 'Shuffle': Music.bShuffled = !Music.bShuffled; return;
	}
	Direction = Action=='MusicPrev' ? -1 : 1;
	Index = Track;
	for(I=0; I<Tracks.Length; ++I)
	{
		Index = (Index+Direction+Tracks.Length)%Tracks.Length;
		if(Tracks[Index])
		{
			SelectTrack(Index);
			Music.PlayTrack(Index);
			return;
		}
	}
	StatusText = "Select at least one track to play.";
}

// False hands control back to the parent with a confirmed close.
function bool HandleKey(name Key)
{
	if(!bInitialized)
		return Key!='Escape';
	if(BindingDialog())
		return Keys.HandleKey(Key);
	if(Key=='XboxTypeS_Y')
		Key = 'Tab';
	else if(Key=='XboxTypeS_Start')
		Key = 'F10';
	if(bTesting || bDiscard)
	{
		if(Key=='Escape' || Key=='RightMouseButton')
			return Confirm(false);
		if(Key=='Enter')
			return Confirm(bAccept);
		if(Key=='Left' || Key=='Right' || Key=='Tab')
			bAccept = !bAccept;
		return true;
	}
	if(PopupID>=0)
	{
		FieldKey(Key);
		return true;
	}
	if(Key=='Escape' || Key=='RightMouseButton')
	{
		if(bRightColumn)
		{
			bRightColumn = false;
			return true;
		}
		return !CloseRequested();
	}
	if(Key=='Tab')
		SwitchTab(TabIndex+1);
	else if(Key=='F10')
		Apply();
	else if((TabIndex==0 || TabIndex==3) && (Key=='PageDown' || Key=='PageUp'))
		CyclePage(Key=='PageDown' ? 1 : -1);
	else if((TabIndex==2 || (TabIndex==1 && Tracks.Length>0)) && !bRightColumn && Key=='PageDown')
		bRightColumn = true;
	else if(bRightColumn && Key=='PageUp' && ((TabIndex==2 && Keys.Choice==0) || (TabIndex==1 && Track==0)))
		bRightColumn = false;
	else if(TabIndex==2 && (bRightColumn || (PointerX>=620 && (Key=='MouseScrollUp' || Key=='MouseScrollDown'))))
	{
		bRightColumn = true;
		Keys.HandleKey(Key);
	}
	else if(TabIndex==1 && Tracks.Length>0 &&
		(bRightColumn || (PointerX>=680 && (Key=='MouseScrollUp' || Key=='MouseScrollDown'))))
	{
		bRightColumn = true;
		switch(Key)
		{
			case 'Up': case 'MouseScrollUp': SelectTrack(Track-1); break;
			case 'Down': case 'MouseScrollDown': SelectTrack(Track+1); break;
			case 'PageUp': SelectTrack(Track-11); break;
			case 'PageDown': SelectTrack(Track+11); break;
			case 'Home': SelectTrack(0); break;
			case 'End': SelectTrack(Tracks.Length-1); break;
			case 'Enter': Playback('Play'); break;
			case 'XboxTypeS_X': case 'SpaceBar': if(Tracks.Length>0) Tracks[Track] = !Tracks[Track]; break;
			case 'Left': Playback('MusicPrev'); break;
			case 'Right': Playback('MusicNext'); break;
		}
	}
	else
		FieldKey(Key);
	return true;
}

function bool Click(int MX, int MY)
{
	local name Action;
	local int Index;

	if(!bInitialized)
		return true;
	Pick(MX,MY,Action,Index);
	if(bTesting || bDiscard)
	{
		if(Action=='Accept' || Action=='Cancel')
			return Confirm(Action=='Accept');
		return true;
	}
	if(BindingDialog())
		return Keys.Click(MX,MY);
	if(FieldClick(Action,Index))
	{
		bRightColumn = false;
		return true;
	}
	if(TabIndex==2 && Keys.Click(MX,MY))
	{
		bRightColumn = true;
		return true;
	}
	switch(Action)
	{
		case 'Tab': SwitchTab(Index); break;
		case 'Prev': CyclePage(-1); break;
		case 'Next': CyclePage(1); break;
		case 'Defaults': ResetDefaults(TabIndex); break;
		case 'Apply': Apply(); break;
		case 'Back': return !CloseRequested();
		case 'Preview': PC.PreviewKillSound(Draft[CS_Kill]); break;
		case 'Include':
			SelectTrack(Index);
			bRightColumn = true;
			Tracks[Index] = !Tracks[Index];
			StatusText = "";
			break;
		case 'Track': SelectTrack(Index); bRightColumn = true; break;
		case 'Scroll':
			FirstTrack = ScrollPosition('Scroll',Tracks.Length,11);
			SelectTrack(Clamp(Track,FirstTrack,FirstTrack+10));
			bRightColumn = true;
			break;
		case 'MusicPrev': case 'Play': case 'Stop': case 'MusicNext': case 'Shuffle':
			Playback(Action);
			break;
	}
	return true;
}
