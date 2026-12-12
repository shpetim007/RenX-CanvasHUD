/** Pause UI. Only a standalone game is frozen, so use real time for transitions. */
class Rx_HUD_CanvasPauseMenu extends Rx_HUD_CanvasView;

enum ECanvasPausePage
{
	PCP_Scores, PCP_Help, PCP_Chat, PCP_Vote, PCP_Suicide, PCP_ChangeTeam, PCP_Donate,
	PCP_Settings, PCP_Resume, PCP_Exit
};

var ECanvasPausePage Page, LastPage, FocusPage, Prompt, AfterSettings;
var Rx_HUD_CanvasSettings SettingsMenu;
var Rx_HUD_CanvasChat Chat;
var Rx_HUD_CanvasDonate Gifts;
var Texture2D Vignette;
var Rx_HUD_CanvasGuide Guide;
var bool bConfirm, bStarted;
var float StartTime;
var int Zoom;

function OpenMenu()
{
	bEnabled = true;
	bStarted = false;
	FocusPage = Page;
	Prompt = PCP_Resume;
	Zoom = 0;
}

function CloseMenu()
{
	bEnabled = false;
	if(Chat != None)
		Chat.CancelEdit();
	if(Gifts != None)
	{
		Gifts.ConfirmAmount = 0;
		Gifts.bEntry = false;
	}
	if(Page == PCP_Settings)
	{
		Page = LastPage;
		if(SettingsMenu!=None)
			SettingsMenu.Shutdown();
		SettingsMenu = None;
	}
}

function Update(float DeltaTime, Rx_HUD HUD)
{
	Super.Update(DeltaTime, HUD);
	if(!bStarted)
	{
		bStarted = true;
		StartTime = HUD.WorldInfo.RealTimeSeconds;
		if(!Available(Page))
			Page = PCP_Scores;
		FocusPage = Page;
	}
	switch(Page)
	{
		case PCP_Settings:
			if(SettingsMenu==None)
				SettingsMenu=new class'Rx_HUD_CanvasSettings';
			SettingsMenu.Update(DeltaTime,HUD);
			break;
		case PCP_Chat:
			if(Chat == None)
				Chat = new class'Rx_HUD_CanvasChat';
			Chat.Update(DeltaTime,HUD);
			break;
		case PCP_Donate:
			if(Gifts == None)
				Gifts = new class'Rx_HUD_CanvasDonate';
			Gifts.Update(DeltaTime,HUD);
			break;
	}
}

function bool Available(ECanvasPausePage Choice)
{
	if(PC == None)
		return false;
	switch(Choice)
	{
		case PCP_Suicide:
			return !RenxHud.bCanvasResultsActive && PC.Pawn != None && PC.Pawn.Health > 0;
		case PCP_ChangeTeam:
			return !RenxHud.bCanvasResultsActive;
		case PCP_Chat:
			return PC.WorldInfo.NetMode != NM_Standalone;
		case PCP_Vote:
			return !RenxHud.bCanvasResultsActive && PC.WorldInfo.NetMode!=NM_Standalone
				&& PC.PlayerReplicationInfo!=None && !PC.PlayerReplicationInfo.bOnlySpectator
				&& PC.Com_Menu==None && PC.VoteHandlerClass!=None && PC.WorldInfo.TimeSeconds>=PC.NextVoteTime;
		case PCP_Donate:
			return !RenxHud.bCanvasResultsActive && PC.PlayerReplicationInfo != None
				&& !PC.PlayerReplicationInfo.bOnlySpectator && PC.GetTeamNum()<2;
	}
	return true;
}

function Nav(ECanvasPausePage Item, string Title, float X, float W, optional bool bBottom)
{
	local float Y;
	Y = bBottom ? 691 : 37;
	Navigation(Item,Title,X,Y,W,Page==Item,FocusPage==Item && Item!=Page,!Available(Item));
}

function Draw()
{
	local float FadeAmount;
	local string Subtitle, Server, Body, Title;

	if(Canvas==None || PC==None)
		return;
	BeginView();
	FadeAmount = FClamp((PC.WorldInfo.RealTimeSeconds-StartTime)*8,0,1);
	Cover(MakeColor(5,15,25,byte(154*FadeAmount)));
	Picture(Vignette,-LeftEdge/Unit,-TopEdge/Unit,Canvas.SizeX/Unit,Canvas.SizeY/Unit,false,FadeAmount*0.38);
	Rect(50,77,1266,1,Border);
	Rect(50,686,1266,1,Border);
	Nav(PCP_Scores,"SCOREBOARD",50,201);
	Nav(PCP_Help,"HOW TO PLAY",252,203);
	Nav(PCP_Chat,"CHAT",514,109);
	Nav(PCP_Vote,"VOTE",624,104);
	Nav(PCP_Suicide,"SUICIDE",729,135);
	Nav(PCP_ChangeTeam,"CHANGE TEAMS",865,217);
	Nav(PCP_Donate,"DONATE CREDITS",1083,233);
	Nav(PCP_Settings,"SETTINGS",50,169,true);
	Nav(PCP_Resume,RenxHud.bCanvasResultsActive ? "RESULTS" : "RESUME",1064,146,true);
	Nav(PCP_Exit,"EXIT",1211,105,true);

	switch(Page)
	{
		case PCP_Settings:
			Subtitle = "CUSTOMIZE YOUR GAME";
			SettingsMenu.Render();
			break;
		case PCP_Help:
			Subtitle = "QUICK TUTORIAL ON HOW TO PLAY";
			DrawHelp();
			break;
		case PCP_Scores:
			if(RenxHud.CanvasMain != None)
			{
				RenxHud.CanvasMain.DrawFullScoreboard(true);
				Subtitle = RenxHud.bCanvasResultsActive ? "MATCH OVER" : RenxHud.CanvasMain.MatchClock;
			}
			break;
		case PCP_Chat:
			Subtitle = "COMMUNICATE WITH YOUR TEAM AND OTHERS";
			Chat.Render(111,133,1144,492,false);
			break;
		case PCP_Donate:
			Subtitle = "DONATE CREDITS TO OTHERS";
			Gifts.Render();
			if(Gifts.ConfirmAmount>0)
			{
				DrawCursor();
				return;
			}
			break;
	}
	if(PC.WorldInfo.NetMode == NM_Standalone)
		Server = "SKIRMISH";
	else if(PC.WorldInfo.GRI != None)
		Server = PC.WorldInfo.GRI.ServerName;
	Label(Server$"    /    "$Caps(PC.WorldInfo.GetMapName(true)),51,90,612,20,Ink);
	Label(Subtitle,681,90,634,20,Ink,2);

	if(Prompt!=PCP_Resume)
	{
		switch(Prompt)
		{
			case PCP_Suicide: Title = "SUICIDE"; Body = "End your current life and return to the spawn screen?"; break;
			case PCP_ChangeTeam: Title = "CHANGE TEAMS"; Body = "Request a change to the other team?"; break;
			case PCP_Exit: Title = "LEAVE MATCH"; Body = "Disconnect from the match and return to the main menu?"; break;
		}
		Dialog(Title,Body,"CONFIRM","CANCEL",bConfirm);
	}
	DrawCursor();
}

function DrawHelp()
{
	if(Guide == None)
		Guide = new class'Rx_HUD_CanvasGuide';
	Guide.Update(0,RenxHud);
	Guide.Render(Zoom);
	Region('Guide',0,161,125,1044,527);
	Button('Guide',0,Zoom==0 ? "ENLARGE GUIDE" : (Zoom==3 ? "SHOW ALL" : "NEXT PANEL"),568,696,230,33,false,false,true);
}

function LeaveSettings()
{
	if(SettingsMenu!=None)
		SettingsMenu.Shutdown();
	SettingsMenu = None;
	Page = LastPage;
	FocusPage = Page;
	if(AfterSettings!=Page && AfterSettings!=PCP_Settings)
		Choose(AfterSettings);
}

function Choose(ECanvasPausePage Choice)
{
	if(!Available(Choice))
		return;
	FocusPage = Choice;
	if(Gifts != None)
		Gifts.bEntry = false;
	switch(Choice)
	{
		case PCP_Vote:
			RenxHud.CloseCanvasPauseMenu();
			PC.EnableVoteMenu(false);
			break;
		case PCP_Resume:
			RenxHud.CloseCanvasPauseMenu();
			break;
		case PCP_Suicide:
		case PCP_ChangeTeam:
		case PCP_Exit:
			Prompt = Choice;
			bConfirm = false;
			break;
		default:
			if(Chat!=None)
				Chat.CancelEdit();
			LastPage = Page;
			Page = Choice;
			Zoom = 0;
			Controls.Length = 0;
			break;
	}
}

function Confirm(bool bAccept)
{
	local ECanvasPausePage Action;
	Action = Prompt;
	Prompt = PCP_Resume;
	FocusPage = Page;
	if(!bAccept || !Available(Action))
		return;
	RenxHud.CloseCanvasPauseMenu();
	switch(Action)
	{
		case PCP_Exit: PC.ConsoleCommand("disconnect"); break;
		case PCP_Suicide: PC.Suicide(); break;
		case PCP_ChangeTeam: PC.ChangeTeam(); break;
	}
}

function HandleKey(name Key)
{
	local int Direction, Next;
	if(PC == None)
		return;
	if(Key=='XboxTypeS_Y' && Page!=PCP_Settings)
		Key = 'Tab';
	if(Prompt!=PCP_Resume)
	{
		if(Key=='Escape')
			Confirm(false);
		else if(Key=='Enter')
			Confirm(bConfirm);
		else if(Key=='Tab' || Key=='Right' || Key=='Left')
			bConfirm = !bConfirm;
		return;
	}
	if(Page==PCP_Settings && SettingsMenu!=None)
	{
		if(!SettingsMenu.bDiscard)
			AfterSettings = LastPage;
		if(!SettingsMenu.HandleKey(Key))
			LeaveSettings();
		return;
	}
	if(FocusPage==Page && Page==PCP_Chat && Chat!=None && Chat.HandleKey(Key))
		return;
	if(FocusPage==Page && Page==PCP_Donate && Gifts!=None && Gifts.HandleKey(Key))
		return;
	if(FocusPage==Page && Page==PCP_Scores && RenxHud.CanvasMain.Board!=None && RenxHud.CanvasMain.Board.HandleKey(Key))
		return;
	if(Key=='Escape' || Key=='XboxTypeS_Start')
	{
		if(Zoom>0)
			Zoom = 0;
		else
			RenxHud.CloseCanvasPauseMenu();
	}
	else if(Key=='Enter' || Key=='SpaceBar')
	{
		if(FocusPage==PCP_Help && Page==PCP_Help)
			Zoom = (Zoom+1)%4;
		else
			Choose(FocusPage);
	}
	else if(Key=='Left' || Key=='Right' || Key=='Tab' || Key=='Up' || Key=='Down'
		|| Key=='PageDown' || Key=='PageUp')
	{
		Direction = (Key=='Left' || Key=='Up' || Key=='PageUp') ? -1 : 1;
		Next = FocusPage;
		do
		{
			Next = (Next+Direction+PCP_MAX)%PCP_MAX;
		}
		until(Available(ECanvasPausePage(Next)));
		FocusPage = ECanvasPausePage(Next);
		if(FocusPage==PCP_Help || FocusPage==PCP_Scores || FocusPage==PCP_Chat || FocusPage==PCP_Donate)
			Choose(FocusPage);
	}
}

function HandleChar(string Ch)
{
	if(Prompt!=PCP_Resume || FocusPage!=Page)
		return;
	if(Page==PCP_Chat && Chat!=None)
		Chat.HandleChar(Ch);
	if(Page==PCP_Donate && Gifts!=None)
		Gifts.HandleChar(Ch);
}

function HandleLeftClick(int MX, int MY)
{
	local name Action;
	local int Index;
	if(Prompt==PCP_Resume)
	{
		if(Page==PCP_Scores && RenxHud.CanvasMain.Board!=None && RenxHud.CanvasMain.Board.bInPause
			&& RenxHud.CanvasMain.Board.Click(MX,MY))
			return;
		if(Page==PCP_Chat && Chat!=None && Chat.Click(MX,MY))
		{
			FocusPage = Page;
			return;
		}
		if(Page==PCP_Donate && Gifts!=None && Gifts.Click(MX,MY))
		{
			FocusPage = Page;
			return;
		}
	}
	Pick(MX,MY,Action,Index);
	if(Page==PCP_Settings && SettingsMenu!=None)
	{
		if(!SettingsMenu.bDiscard)
			AfterSettings = LastPage;
		if(!SettingsMenu.IsModal() && Action=='Nav')
		{
			AfterSettings = ECanvasPausePage(Index);
			if(SettingsMenu.CloseRequested())
				LeaveSettings();
		}
		else if(!SettingsMenu.Click(MX,MY))
			LeaveSettings();
		return;
	}
	switch(Action)
	{
		case 'Nav': Choose(ECanvasPausePage(Index)); break;
		case 'Guide': Zoom = (Zoom+1)%4; break;
		case 'Accept': Confirm(true); break;
		case 'Cancel': Confirm(false); break;
		case 'Back': Choose(LastPage); break;
	}
}

defaultproperties
{
	bEnabled=false
	Page=PCP_Help
	Prompt=PCP_Resume
	Vignette=Texture2D'RenXPauseMenu.T_PauseMenu_Vignette'
}
