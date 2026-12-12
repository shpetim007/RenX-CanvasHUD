/**
 * Native Canvas replacement for Renegade X's always-on Scaleform HUD movies.
 *
 * This component deliberately owns display state (messages, tips, votes and
 * contextual menus) so the gameplay HUD can run without starting a GFx movie.
 * Full-screen front-end and pause screens remain separate from this component.
 */
class Rx_HUD_CanvasMain extends Rx_Hud_Component
	DependsOn(Rx_GFxHud);

struct CanvasTextRun
{
	var string Text;
	var color TextColor;
};

struct CanvasHUDMessage
{
	var color TextColor;
	var float ExpireTime;
	var byte Channel;
	var array<CanvasTextRun> Runs;
};

struct OverviewCountRow
{
	var class UnitType;
	var string Label;
	var int Count;
};

var array<CanvasHUDMessage> Messages;
var string CommanderName, CommanderText;
var array<string> CommanderLines;
var float CommanderExpires, CommanderWrapWidth, CommanderTextScale, CommanderWidth;
var array<MenuOption> MenuOptions;
var array<string> HelpLines;

var int LastMatchSecond;
var string MatchClock;
var string GameplayTip, InteractionTip, TargetPrompt;
var Pawn InteractionPawn;
var float NextInteractionCheck;
var string SubtitleText;
var string VoteText;
var string LoadingText;
var float LoadingProgress;
var float DamageExpiry[8];
var float CachedHUDScale;
var int PlayerPosition;
var int RankedPlayerCount;
var float VoteExpireTime;
var int VoteYes;
var int VoteNo;
var int VoteNeeded;
var bool bShowSideMenu;
var bool bShowHelp;
var bool bShowLoading;
var bool bShowOverview;
var bool bShowFullScoreboard;
var Rx_HUD_CanvasScoreboard Board;
var bool bHUDTextRenderInfoReady;
var Rx_HUD_CanvasMap MapRenderer;
var FontRenderInfo HUDTextRenderInfo;

var Font HUDFont;
var float TextScale;
var int FirstOverviewRow, OverviewRows, OverviewPlayers;
var float OverviewUnit;
var int BleedEffect;
var float BleedUntil;
var Weapon LoadingOwner;
var Color PanelColor;
var Color PanelBorderColor;
var Color HealthColor;
var Color ArmorColor;
var Color AmmoColor;
var Color GDIColor;
var Color NodColor;
var Color NeutralColor;
var Texture2D ResourceMineIcon;
var Texture2D ResourceVehicleIcons[2];
var Texture2D VetRankTextures[4];
var Rx_HUD_CanvasRespawn Respawn;
var Rx_HUD_CanvasDigits Digits;
var int CachedTeamPlayerCounts[2];
var float NextTeamCountRefreshTime;
var array<Rx_Building> CachedGDIBuildings;
var array<Rx_Building> CachedNodBuildings;
var WorldInfo CachedBuildingWorld;
var float NextBuildingCacheTime;
var bool bBuildingCacheReady;
var Pawn CachedWeaponOwner;
var array<Rx_Weapon> CachedWeapons;
var float NextWeaponCacheTime, WeaponWheelTop;
var array<PlayerReplicationInfo> CachedSortedPlayers;
var float NextScoreboardCacheTime;
var array<OverviewCountRow> CachedCharacterRows;
var array<OverviewCountRow> CachedVehicleRows;
var int CachedOverviewTeam;
var float NextOverviewCountRefreshTime;
var int CachedLayoutWidth;
var int CachedLayoutHeight;
var string CachedLayoutMapName;
var float LayoutGlobalScale;
var float LayoutHorizontalOffset;
var float LayoutVerticalOffset;
var float LayoutHorizontalSafeZone;
var float LayoutVerticalSafeZone;
var float LayoutMinimapScale;
var float LayoutMessageScale;
var float LayoutScoreboardScale;
var float LayoutOverviewScale;
var float LayoutTerrainScale;
var Texture2D WhiteTexture;
var array<CanvasUVTri> ActiveSegmentTriangles;
var array<CanvasUVTri> InactiveSegmentTriangles;

function Update(float DeltaTime, Rx_HUD HUD)
{
	local int i;
	local float XL, YL;

	Super.Update(DeltaTime, HUD);
	if(Digits==None)
		Digits = new class'Rx_HUD_CanvasDigits';
	TargetPrompt = "";
	ResolveLayout();
	UpdateMatchClock(Rx_GRI(HUD.WorldInfo.GRI));
	if(HUD.PendingBleed>0)
	{
		BleedEffect = HUD.PendingBleed;
		BleedUntil = HUD.WorldInfo.TimeSeconds+1.3;
		HUD.PendingBleed = 0;
	}
	if(HUD.PlayerOwner.Pawn==None)
		BleedUntil = 0;
	if(bShowLoading && (HUD.PlayerOwner.Pawn==None || LoadingOwner!=HUD.PlayerOwner.Pawn.Weapon))
		HideLoading();
	if(!bHUDTextRenderInfoReady && Canvas!=None)
	{
		Canvas.Font = HUDFont;
		Canvas.TextSize("Ag",XL,YL);
		// Convert the HUD's nominal 34-pixel text units to the authored
		// distance field font. Use the same metrics for drawing and wrapping.
		TextScale = 34.0/FMax(1,YL);
		HUDTextRenderInfo = Canvas.CreateFontRenderInfo(false,true);
		bHUDTextRenderInfoReady = true;
	}
	if(MapRenderer == None)
		MapRenderer = new class'Rx_HUD_CanvasMap';
	MapRenderer.SetLayout(LayoutGlobalScale, LayoutHorizontalOffset,
		LayoutVerticalOffset, LayoutHorizontalSafeZone, LayoutVerticalSafeZone,
		LayoutMinimapScale, LayoutOverviewScale, LayoutTerrainScale);
	MapRenderer.Update(DeltaTime, HUD);
	for(i = Messages.Length - 1; i >= 0; --i)
	{
		if(Messages[i].ExpireTime <= HUD.WorldInfo.TimeSeconds)
			Messages.Remove(i, 1);
	}

	if(CommanderText!="" && CommanderExpires<=HUD.WorldInfo.TimeSeconds)
	{
		CommanderText="";
		CommanderName="";
		CommanderLines.Length=0;
	}
	if(VoteExpireTime > 0 && VoteExpireTime <= HUD.WorldInfo.TimeSeconds)
	{
		VoteText = "";
		VoteExpireTime = 0;
	}
}

function ResolveLayout()
{
	local string CurrentMapName;
	local float HUDScale;

	if(Canvas == None || RenxHud == None || RenxHud.WorldInfo == None)
		return;

	CurrentMapName = RenxHud.WorldInfo.GetMapName(true);
	HUDScale = RenxHud.SystemSettingsHandler != None
		? FClamp(RenxHud.SystemSettingsHandler.HUDScale, 75, 125) / 100.0 : 1.0;
	if(CachedLayoutWidth == Canvas.SizeX && CachedLayoutHeight == Canvas.SizeY
		&& CachedLayoutMapName == CurrentMapName && CachedHUDScale == HUDScale)
		return;

	CachedLayoutWidth = Canvas.SizeX;
	CachedLayoutHeight = Canvas.SizeY;
	CachedLayoutMapName = CurrentMapName;
	CachedHUDScale = HUDScale;
	class'Rx_HUD_CanvasConfig'.static.ResolveLayout(
		CachedLayoutWidth, CachedLayoutHeight, CachedLayoutMapName,
		LayoutGlobalScale, LayoutHorizontalOffset, LayoutVerticalOffset,
		LayoutHorizontalSafeZone, LayoutVerticalSafeZone, LayoutMinimapScale,
		LayoutMessageScale, LayoutScoreboardScale, LayoutOverviewScale, LayoutTerrainScale);
	LayoutGlobalScale *= HUDScale;

	`log("Rx_HUD Canvas layout:" @ CachedLayoutWidth$"x"$CachedLayoutHeight
		@ CachedLayoutMapName @ "scale="$LayoutGlobalScale
		@ "minimap="$LayoutMinimapScale @ "messages="$LayoutMessageScale
		@ "scoreboard="$LayoutScoreboardScale @ "overview="$LayoutOverviewScale @ "terrain="$LayoutTerrainScale);
}

function AddMessage(string InText, optional float LifeTime = 8.0, optional byte Channel = 0, optional Color InColor)
{
	local CanvasHUDMessage NewMessage;

	if(InColor.A == 0)
	{
		InColor=ColorWhite;
		if(Channel==2)
			InColor=NeutralColor;
		else if(Channel==3)
			InColor=GDIColor;
		else if(Channel==4)
			InColor.A=235;
		else if(Channel==5)
		{
			InColor.R=255; InColor.G=220; InColor.B=70; InColor.A=255;
		}
		else if(Channel==6)
		{
			InColor.R=70; InColor.G=255; InColor.B=90; InColor.A=255;
		}
	}

	// Keep the legacy font-color spans. They encode team chat, global-chat
	// sender, killer and victim colors and are rendered natively below.
	NewMessage.TextColor = InColor;
	ParseRichText(InText,InColor,NewMessage.Runs);
	if(Channel==0 || Channel==1)
		LifeTime=FMax(8.0,LifeTime);
	else if(Channel==2)
		// General notifications (crate pickups, missile warnings, etc.) should
		// be readable without occupying the feed as long as chat or radio.
		LifeTime=FClamp(LifeTime,2.5,4.0);
	else if(Channel==3)
		LifeTime=FMax(7.0,LifeTime);
	else if(Channel==4)
		LifeTime=FMax(8.0,LifeTime);
	else if(Channel==6)
		LifeTime=FClamp(LifeTime,4.0,8.0);
	NewMessage.ExpireTime = RenxHud.WorldInfo.TimeSeconds + FMax(2.5, LifeTime);
	NewMessage.Channel = Channel;
	Messages.AddItem(NewMessage);

	while(Messages.Length > 24)
		Messages.Remove(0, 1);
}

function ShowCommanderMessage(string SenderName, string Body, int Frames)
{
	// Rx_GFxHud.AddCTextMessage uses frames 3..253 of the 30 fps HUD movie.
	// Replace an older callout immediately. Both remain in team chat history.
	CommanderName=SenderName;
	CommanderText=Body;
	CommanderExpires=RenxHud.WorldInfo.TimeSeconds+Min(Frames,250)/30.0;
	CommanderLines.Length=0;
}

function DrawCommanderMessage()
{
	local int I;
	local float S, X, Y, W, H, Width, Opacity, XL, YL;
	local Color Pink;

	if(CommanderText=="")
		return;
	S=FMin(GetScale()*LayoutMessageScale,FMin(Canvas.SizeX/970.0,Canvas.SizeY/610.0));
	Width=FMin(760*S,Canvas.SizeX*0.72);
	Canvas.Font=HUDFont;
	if(CommanderLines.Length==0 || CommanderWrapWidth!=Width || CommanderTextScale!=S)
	{
		CommanderTextScale=S;
		CommanderWrapWidth=Width;
		class'Rx_HUD_CanvasView'.static.WrapText(Canvas,CommanderText,Width,0.80*S*TextScale,CommanderLines,6);
		CommanderWidth=230*S;
		for(I=0;I<CommanderLines.Length;++I)
		{
			Canvas.TextSize(CommanderLines[I],XL,YL,0.80*S*TextScale,0.80*S*TextScale);
			CommanderWidth=FMax(CommanderWidth,XL);
		}
	}

	// Grow upwards, leaving the reticle and interaction hints clear.
	Opacity=FClamp((CommanderExpires-RenxHud.WorldInfo.TimeSeconds)/0.5,0,1);
	X=Canvas.SizeX*0.5;
	W=CommanderWidth+40*S;
	H=(32+28*CommanderLines.Length)*S;
	Y=Canvas.SizeY*0.40-H;
	Pink=MakeColor(255,110,166,byte(255*Opacity));
	DrawAccent(X-W*0.5,Y,W,H,MakeColor(10,7,17,byte(182*Opacity)));
	DrawAccent(X-W*0.5,Y,2*S,H,Pink);
	DrawAccent(X+W*0.5-2*S,Y,2*S,H,Pink);
	DrawTextAt("COMMANDER   /   "$Caps(CommanderName),X,Y+5*S,
		MakeColor(255,216,229,byte(255*Opacity)),0.46*S,1,W-22*S);
	for(I=0;I<CommanderLines.Length;++I)
		DrawTextAt(CommanderLines[I],X,Y+(23+28*I)*S,Pink,0.80*S,1,Width);
}

function SetGameplayTip(string InText)
{
	GameplayTip = StripMarkup(InText);
}

function SetSubtitle(string InText)
{
	SubtitleText = StripMarkup(InText);
}

function SetVote(string InText, int YesVotes, int NoVotes, int YesNeeded, int SecondsLeft)
{
	VoteText = StripMarkup(InText);
	VoteYes = YesVotes;
	VoteNo = NoVotes;
	VoteNeeded = YesNeeded;
	VoteExpireTime = RenxHud.WorldInfo.TimeSeconds + FMax(1, SecondsLeft);
}

function SetMenuOptions(array<MenuOption> InOptions)
{
	MenuOptions = InOptions;
	bShowSideMenu = true;
	// The commander handler sends fresh contextual help after the options.
	bShowHelp = false;
}

function SetHelpLines(array<string> InLines)
{
	HelpLines = InLines;
	bShowHelp = true;
}

function SetSideMenuVisible(bool bVisible)
{
	bShowSideMenu = bVisible;
	if(!bVisible)
		bShowHelp = false;
}

// DisplayHit reports an incoming world position. Preserve concurrent hits
// from different directions without showing an outgoing hit confirmation.
function RecordDamage(vector SourceLocation, class<Rx_DmgType> DamageClass)
{
	local vector ViewLocation;
	local rotator ViewRotation, Bearing;
	local int Sector;

	if(DamageClass == None || DamageClass.static.IsUnsourcedDamage() || RenxHud.PlayerOwner.Pawn == None)
		return;

	RenxHud.PlayerOwner.GetPlayerViewPoint(ViewLocation, ViewRotation);
	Bearing = rotator(SourceLocation - RenxHud.PlayerOwner.Pawn.Location);
	Sector = ((Bearing.Yaw - ViewRotation.Yaw + 4096) & 65535) / 8192;
	DamageExpiry[Sector] = RenxHud.WorldInfo.TimeSeconds + 0.8;
}

function ShowLoading(float Progress, string InText)
{
	if(RenxHud.PlayerOwner.Pawn==None)
		return;
	LoadingOwner = RenxHud.PlayerOwner.Pawn.Weapon;
	LoadingProgress = FClamp(Progress, 0.0, 1.0);
	LoadingText = StripMarkup(InText);
	bShowLoading = true;
}

function HideLoading()
{
	LoadingOwner = None;
	bShowLoading = false;
}

function Draw()
{
	if(!bEnabled || Canvas == None || RenxHud == None)
		return;

	Canvas.Font = HUDFont;
	if(bShowOverview)
	{
		DrawOverviewMap();
		return;
	}
	if(bShowFullScoreboard)
	{
		DrawFullScoreboard();
		return;
	}
	if(MapRenderer != None)
	{
		MapRenderer.MinimapSize = 0;
		if(RenxHud.SystemSettingsHandler == None || RenxHud.SystemSettingsHandler.bMinimap)
			MapRenderer.DrawMinimap(GetMapPawn());
	}
	if(RenxHud.SystemSettingsHandler == None || RenxHud.SystemSettingsHandler.bTeamInfo)
	{
		DrawMatchInfo();
		DrawBuildingStrip();
	}
	if(RenxHud.SystemSettingsHandler == None || RenxHud.SystemSettingsHandler.bGameInfo)
		DrawHudDataCounters();
	if(RenxHud.SystemSettingsHandler == None || RenxHud.SystemSettingsHandler.bPersonalInfo)
		DrawPersonalScore();
	DrawPawnInfo();
	if(RenxHud.PlayerOwner.IsInState('Dead') || RenxHud.PlayerOwner.IsInState('PlayerWaiting'))
	{
		if(Respawn==None)
			Respawn = new class'Rx_HUD_CanvasRespawn';
		Respawn.Update(0,RenxHud);
		Respawn.Render();
	}
	else if(Respawn!=None)
		Respawn.bWasOpen = false;
	DrawSpectatorInfo();
	if(!bShowSideMenu && !bShowHelp)
	{
		DrawMessages();
		if(RenxHud.TargetingBox!=None && RenxHud.DrawTargetBox)
			DrawTrainingReadout(Rx_RangeDummy_NoArmour(RenxHud.TargetingBox.TargetedActor));
	}
	DrawVote();
	DrawTipsAndSubtitles();
	DrawSideMenu();
	DrawLoading();
	DrawDamageDirections();
}

function DrawFullScoreboard(optional bool bInPause)
{
	if(Board == None)
		Board = new class'Rx_HUD_CanvasScoreboard';
	Board.Update(0,RenxHud);
	Board.Render(bInPause);
}

// Use the available pixels for dense rosters. Keep lines legible at 720p
// and allow paging before they shrink to the size of individual strokes.
function int RosterCapacity(float Height, float Unit, float MaxRowH)
{
	return Max(1,int(Height/FMax(1,FClamp(13.5,9.75*Unit,MaxRowH*Unit))));
}

function RefreshScoreboardCache(Rx_GRI GRI)
{
	local int I;

	if(GRI==None || RenxHud.WorldInfo.TimeSeconds<NextScoreboardCacheTime)
		return;
	CachedSortedPlayers.Length=0;
	for(I=0;I<GRI.PRIArray.Length;++I)
		if(Rx_PRI(GRI.PRIArray[I]) != None && !Rx_PRI(GRI.PRIArray[I]).bIsScripted
			&& !GRI.PRIArray[I].bIsSpectator && GRI.PRIArray[I].GetTeamNum() <= TEAM_NOD)
			CachedSortedPlayers.AddItem(GRI.PRIArray[I]);
	CachedSortedPlayers.Sort(SortCanvasPRI);
	RankedPlayerCount = CachedSortedPlayers.Length;
	PlayerPosition = CachedSortedPlayers.Find(RenxHud.PlayerOwner.PlayerReplicationInfo) + 1;
	NextScoreboardCacheTime = RenxHud.WorldInfo.TimeSeconds + (bShowFullScoreboard ? 0.25 : 0.5);
}

function int GetTeamScore(Rx_GRI GRI, int TeamIndex)
{
	if(GRI!=None && TeamIndex>=TEAM_GDI && TeamIndex<=TEAM_NOD && TeamIndex<GRI.Teams.Length
		&& Rx_TeamInfo(GRI.Teams[TeamIndex])!=None)
		return Rx_TeamInfo(GRI.Teams[TeamIndex]).GetRenScore();
	return 0;
}

function string GetScoreboardRole(Rx_PRI PRI)
{
	local class<Rx_Vehicle> VehicleClass;
	local class<Rx_FamilyInfo> FamilyClass;

	if(PRI==None)
		return "";
	VehicleClass=class<Rx_Vehicle>(PRI.GetPawnVehicleClass());
	if(VehicleClass!=None)
		return Left(Caps(VehicleClass.default.UIString),15);
	FamilyClass=class<Rx_FamilyInfo>(PRI.CharClassInfo);
	if(FamilyClass!=None)
		return Left(Caps(FamilyClass.default.UIString),15);
	return "INFANTRY";
}

function int SortCanvasPRI(coerce PlayerReplicationInfo A, coerce PlayerReplicationInfo B)
{
	if(Rx_PRI(A)==None || Rx_PRI(B)==None)
		return 0;
	if(Rx_PRI(A).GetRenScore()>Rx_PRI(B).GetRenScore())
		return 1;
	if(Rx_PRI(A).GetRenScore()<Rx_PRI(B).GetRenScore())
		return -1;
	return 0;
}

function DrawOverviewMap()
{
	local Pawn CenterPawn;
	local float S, MapSize, X, Y, BaseY, BaseW, RosterW, LeftX, Width, Gap;
	local float PadX, PadY, AvailableW, AvailableH;
	local string CloseKey, Caption;

	CenterPawn=GetMapPawn();
	S=FMin(GetScale(),FMin(Canvas.SizeY/660.0,Canvas.SizeX/945.0));
	OverviewUnit=S;
	Gap=9*S;
	PadX=FMin(Canvas.SizeX*0.15,(14+FMax(0,LayoutHorizontalSafeZone))*S);
	PadY=FMin(Canvas.SizeY*0.15,(9+FMax(0,LayoutVerticalSafeZone))*S);
	AvailableW=Canvas.SizeX-2*PadX;
	AvailableH=Canvas.SizeY-2*PadY-103*S;
	MapSize=FMin(FMin(AvailableH,AvailableW*0.64),Canvas.SizeY*0.86*LayoutGlobalScale*LayoutOverviewScale);
	RosterW=FMin(AvailableW-MapSize-Gap,FMax(380*S,MapSize*0.71));
	Width=RosterW+Gap+MapSize;
	LeftX=FClamp((Canvas.SizeX-Width)*0.5+LayoutHorizontalOffset*S,PadX,Canvas.SizeX-PadX-Width);
	X=LeftX+RosterW+Gap;
	Y=PadY+34*S+FClamp((AvailableH-MapSize)*0.5+LayoutVerticalOffset*S,0,AvailableH-MapSize);

	DrawAccent(0,0,Canvas.SizeX,Canvas.SizeY,MakeColor(2,7,13,125));
	DrawTextAt("TACTICAL OVERVIEW",LeftX,Y-31*S,ColorWhite,0.64*S,0,RosterW);
	DrawTextAt(Caps(RenxHud.WorldInfo.GetMapName(true))$"    /    "$MatchClock,X,Y-27*S,
		MakeColor(198,226,241,255),0.50*S,0,MapSize*0.52);
	if(MapRenderer!=None && MapRenderer.CanDrawMap(CenterPawn,true))
		MapRenderer.DrawOverview(CenterPawn,X,Y,MapSize);
	else
	{
		DrawRosterPanel(X,Y,MapSize,MapSize);
		DrawTextAt("MAP DATA UNAVAILABLE",X+MapSize*0.5,Y+MapSize*0.5-12*S,NeutralColor,0.61*S,1,MapSize-12*S);
	}

	DrawOverviewRoster(LeftX,Y,RosterW,MapSize);
	CloseKey=BoundKey("GBA_ToggleOverviewMap");
	Caption=(OverviewPlayers>OverviewRows ? "PGUP / PGDN    " : "")$(CloseKey=="" ? "[ESC]" : CloseKey)$"  CLOSE";
	DrawTextAt(Caption,X+MapSize,Y-26*S,ColorWhite,0.45*S,2,MapSize*0.46);

	RefreshBuildingCache();
	BaseY=Y+MapSize+Gap;
	BaseW=(Width-Gap)*0.5;
	DrawRosterPanel(LeftX,BaseY,BaseW,60*S);
	DrawRosterPanel(LeftX+BaseW+Gap,BaseY,BaseW,60*S);
	DrawBaseStatus(TEAM_GDI,CachedGDIBuildings,LeftX,BaseY,BaseW,60*S,S);
	DrawBaseStatus(TEAM_NOD,CachedNodBuildings,LeftX+BaseW+Gap,BaseY,BaseW,60*S,S);
}

function DrawOverviewRoster(float X, float Y, float W, float H)
{
	local float PlayerH, Gap, CharacterW, CountH;
	local int CountRows;

	if(RenxHud.PlayerOwner.GetTeamNum()>TEAM_NOD ||
		(RenxHud.PlayerOwner.PlayerReplicationInfo!=None && RenxHud.PlayerOwner.PlayerReplicationInfo.bOnlySpectator))
	{
		DrawSpectatorRoster(X,Y,W,H);
		return;
	}

	RefreshOverviewCountRows();
	// Two infantry columns and one vehicle column leave space for a full
	// team above them, without losing the zero counts or custom classes.
	Gap=6*OverviewUnit;
	CharacterW=(W-Gap)*0.66;
	CountRows=Max(1,Max((CachedCharacterRows.Length+1)/2,CachedVehicleRows.Length));
	CountH=FMin(H*0.36,(30+14*CountRows)*OverviewUnit);
	PlayerH=H-Gap-CountH;
	DrawOverviewPlayerTable(X,Y,W,PlayerH);
	DrawOverviewCountTable(X,Y+PlayerH+Gap,CharacterW,CountH,"INFANTRY",CachedCharacterRows,2,CountRows);
	DrawOverviewCountTable(X+CharacterW+Gap,Y+PlayerH+Gap,W-CharacterW-Gap,CountH,"VEHICLES",CachedVehicleRows,1,CountRows);
}

function DrawRosterPanel(float X, float Y, float W, float H)
{
	DrawAccent(X,Y,W,H,MakeColor(4,15,24,198));
}

function DrawRosterHeading(string Title, float X, float Y, float W, Color C)
{
	local float S;
	local string RangeText;

	S=OverviewUnit;
	RangeText=string(OverviewPlayers)$(OverviewPlayers==1 ? " PLAYER" : " PLAYERS");
	if(OverviewPlayers>OverviewRows)
		RangeText=string(FirstOverviewRow+1)$"-"$Min(FirstOverviewRow+OverviewRows,OverviewPlayers)$" / "$OverviewPlayers;
	DrawTextAt(Title,X+9*S,Y+3*S,C,0.51*S,0,W*0.61);
	DrawTextAt(RangeText,X+W-9*S,Y+4*S,ColorWhite,0.43*S,2,W*0.32);
	DrawAccent(X+9*S,Y+23*S,W-18*S,FMax(S,1),MakeColor(139,186,205,88));
}

function DrawSpectatorRoster(float X, float Y, float W, float H)
{
	local float S, RowH, RowY;
	local int I;
	local Rx_PRI PRI;
	local Rx_GRI GRI;
	local Color C;

	GRI = Rx_GRI(RenxHud.WorldInfo.GRI);
	if(GRI==None)
		return;
	RefreshScoreboardCache(GRI);
	S = OverviewUnit;
	OverviewPlayers = CachedSortedPlayers.Length;
	OverviewRows = RosterCapacity(H-44*S,S,16);
	RowH = FMin(16*S,(H-44*S)/Clamp(OverviewPlayers,1,OverviewRows));
	FirstOverviewRow = Clamp(FirstOverviewRow,0,Max(0,OverviewPlayers-OverviewRows));
	DrawRosterPanel(X,Y,W,H);
	DrawRosterHeading("SPECTATOR   /   BOTH TEAMS",X,Y,W,NeutralColor);
	DrawTextAt("PLAYER",X+8*S,Y+25*S,ColorWhite,0.43*S,0);
	DrawTextAt("SCORE",X+W*0.68,Y+25*S,ColorWhite,0.43*S,2,W*0.2);
	DrawTextAt("K",X+W*0.83,Y+25*S,ColorWhite,0.43*S,2);
	DrawTextAt("D",X+W-8*S,Y+25*S,ColorWhite,0.43*S,2);
	for(I=FirstOverviewRow; I<Min(OverviewPlayers,FirstOverviewRow+OverviewRows); ++I)
	{
		PRI = Rx_PRI(CachedSortedPlayers[I]);
		if(PRI==None)
			continue;
		C = PRI.GetTeamNum()==TEAM_GDI ? GDIColor : NodColor;
		RowY = Y+42*S+(I-FirstOverviewRow)*RowH;
		DrawTextAt(PRI.GetHumanReadableName(),X+8*S,RowY,C,RowH/36,0,W*0.46);
		DrawTextAt(string(PRI.GetRenScore()),X+W*0.68,RowY,ColorWhite,RowH/36,2,W*0.19);
		DrawTextAt(string(PRI.GetRenKills()),X+W*0.83,RowY,ColorWhite,RowH/36,2,W*0.13);
		DrawTextAt(string(PRI.Deaths),X+W-8*S,RowY,ColorWhite,RowH/36,2,W*0.13);
	}
	if(OverviewPlayers==0)
		DrawTextAt("No players on the field",X+W*0.5,Y+62*S,ColorWhite,0.50*S,1,W-20*S);
}

function DrawOverviewPlayerTable(float X, float Y, float W, float H)
{
	local Rx_GRI GRI;
	local Rx_PRI PRI;
	local class<Rx_Vehicle> VehicleClass;
	local class<Rx_FamilyInfo> FamilyClass;
	local int I, Row, TeamIndex;
	local float S, RowH, RowY;
	local string ClassText, VehicleText;
	local Color C;
	local bool bLocal;

	GRI=Rx_GRI(RenxHud.WorldInfo.GRI);
	S=OverviewUnit;
	if(GRI==None || W<120*S)
		return;
	TeamIndex=RenxHud.PlayerOwner.GetTeamNum();
	RefreshScoreboardCache(GRI);
	OverviewPlayers=0;
	for(I=0;I<CachedSortedPlayers.Length;++I)
		if(CachedSortedPlayers[I]!=None && CachedSortedPlayers[I].GetTeamNum()==TeamIndex)
			++OverviewPlayers;
	OverviewRows=RosterCapacity(H-44*S,S,16);
	FirstOverviewRow=Clamp(FirstOverviewRow,0,Max(0,OverviewPlayers-OverviewRows));
	RowH=FMin(16*S,(H-44*S)/Clamp(OverviewPlayers,1,OverviewRows));
	DrawRosterPanel(X,Y,W,H);
	C=MakeColor(151,187,205,255);
	DrawTextAt("PLAYER",X+10*S,Y+25*S,C,0.41*S,0);
	DrawTextAt("CR",X+W*0.43,Y+25*S,C,0.41*S,2);
	DrawTextAt("CLASS",X+W*0.46,Y+25*S,C,0.41*S,0);
	DrawTextAt("VEHICLE",X+W*0.74,Y+25*S,C,0.41*S,0,W*0.24);
	Row=0;
	for(I=0;I<CachedSortedPlayers.Length;++I)
	{
		PRI=Rx_PRI(CachedSortedPlayers[I]);
		if(PRI==None || PRI.GetTeamNum()!=TeamIndex)
			continue;
		if(Row>=FirstOverviewRow && Row<FirstOverviewRow+OverviewRows)
		{
			VehicleClass=class<Rx_Vehicle>(PRI.GetPawnVehicleClass());
			FamilyClass=class<Rx_FamilyInfo>(PRI.CharClassInfo);
			ClassText=FamilyClass!=None ? FamilyClass.default.UIString : "";
			if(PRI.isSpy())
				ClassText="[SPY] "$ClassText;
			VehicleText=VehicleClass!=None ? VehicleClass.default.UIString : "";
			RowY=Y+42*S+(Row-FirstOverviewRow)*RowH;
			bLocal=PRI==RenxHud.PlayerOwner.PlayerReplicationInfo;
			if(bLocal || (Row&1)==1)
				DrawAccent(X,RowY,W,RowH,bLocal ? MakeColor(39,191,168,62) : MakeColor(124,181,216,16));
			C=bLocal ? NeutralColor : ColorWhite;
			DrawTextAt(PRI.GetHumanReadableName(),X+10*S,RowY,C,RowH/36,0,W*0.30);
			DrawTextAt(string(int(PRI.GetCredits())),X+W*0.43,RowY,ColorWhite,RowH/36,2,W*0.10);
			DrawTextAt(ClassText,X+W*0.46,RowY,ColorWhite,RowH/36,0,W*0.26);
			DrawTextAt(VehicleText,X+W*0.74,RowY,ColorWhite,RowH/36,0,W*0.26-8*S);
		}
		++Row;
	}
	DrawRosterHeading(TeamIndex==TEAM_GDI ? "GDI ROSTER" : "NOD ROSTER",X,Y,W,TeamIndex==TEAM_GDI ? GDIColor : NodColor);
}

function bool OverviewKey(name Key)
{
	local int Direction, Page;
	if(Key=='Escape')
	{
		RenxHud.CloseOverviewMap();
		return true;
	}
	if(Key!='PageUp' && Key!='PageDown' && Key!='MouseScrollUp' && Key!='MouseScrollDown')
		return false;
	if(OverviewPlayers<=OverviewRows)
		return true;
	Direction = (Key=='PageUp' || Key=='MouseScrollUp') ? -1 : 1;
	Page = (Key=='PageUp' || Key=='PageDown') ? OverviewRows : 1;
	FirstOverviewRow = Clamp(FirstOverviewRow+Direction*Page,0,OverviewPlayers-OverviewRows);
	return true;
}

function RefreshOverviewCountRows()
{
	local int TeamIndex;

	TeamIndex=RenxHud.PlayerOwner.GetTeamNum();
	if(TeamIndex==CachedOverviewTeam
		&& RenxHud.WorldInfo.TimeSeconds<NextOverviewCountRefreshTime)
		return;
	CachedCharacterRows.Length=0;
	CachedVehicleRows.Length=0;
	BuildOverviewCountRows(CachedCharacterRows,CachedVehicleRows);
	CachedOverviewTeam=TeamIndex;
	NextOverviewCountRefreshTime=RenxHud.WorldInfo.TimeSeconds+0.5;
}

function AddOverviewCountRow(out array<OverviewCountRow> Rows, string Caption, optional class UnitType)
{
	local OverviewCountRow Row;
	Row.Label = Caption;
	Row.UnitType = UnitType;
	Rows.AddItem(Row);
}

function BuildOverviewCountRows(out array<OverviewCountRow> CharacterRows,
	out array<OverviewCountRow> VehicleRows)
{
	local Rx_MapInfo MI;
	local Rx_PRI Member;
	local PlayerReplicationInfo PRI;
	local class<Rx_FamilyInfo> FamilyClass, EpicClass;
	local class<Rx_Vehicle_PTInfo> PTClass;
	local class ActiveClass;
	local int I, N, TeamIndex, SpyRow, SpecialRow;
	local bool bGDI;

	if(MapRenderer==None || MapRenderer.MapInfo==None || RenxHud.WorldInfo.GRI==None)
		return;
	MI = MapRenderer.MapInfo;
	TeamIndex = RenxHud.PlayerOwner.GetTeamNum();
	bGDI = TeamIndex==TEAM_GDI;
	EpicClass = bGDI ? class'Rx_FamilyInfo_GDI_Sydney_Suit' : class'Rx_FamilyInfo_Nod_Raveshaw_Mutant';

	// Respect the map's custom catalogues. Keep one Epic row even on maps
	// that list the special family as a normal purchase.
	N = bGDI ? MI.GDIInfantryArray.Length : MI.NodInfantryArray.Length;
	for(I=0; I<N; ++I)
	{
		FamilyClass = bGDI ? MI.GDIInfantryArray[I] : MI.NodInfantryArray[I];
		if(FamilyClass!=None && FamilyClass!=EpicClass && CharacterRows.Find('UnitType',FamilyClass)<0)
			AddOverviewCountRow(CharacterRows,FamilyClass.default.UIString,FamilyClass);
	}
	AddOverviewCountRow(CharacterRows,"Epic",EpicClass);
	SpyRow = CharacterRows.Length;
	AddOverviewCountRow(CharacterRows,"Spies");

	N = bGDI ? MI.GDIVehicleArray.Length : MI.NodVehicleArray.Length;
	for(I=0; I<N; ++I)
	{
		PTClass = bGDI ? MI.GDIVehicleArray[I] : MI.NodVehicleArray[I];
		if(PTClass!=None && PTClass.default.VehicleClass!=None &&
			VehicleRows.Find('UnitType',PTClass.default.VehicleClass)<0)
			AddOverviewCountRow(VehicleRows,PTClass.default.VehicleClass.default.UIString,PTClass.default.VehicleClass);
	}
	SpecialRow = VehicleRows.Length;
	AddOverviewCountRow(VehicleRows,"Special");

	// GetPawnClass matches the SDK overview. A driver contributes to the
	// vehicle total once, without adding a second entry for their infantry.
	foreach RenxHud.WorldInfo.GRI.PRIArray(PRI)
	{
		Member = Rx_PRI(PRI);
		if(Member==None || Member.bIsSpectator || Member.bIsScripted || Member.GetTeamNum()!=TeamIndex)
			continue;
		ActiveClass = Member.GetPawnClass();
		if(ActiveClass==None)
			continue;
		if(Member.isSpy())
			++CharacterRows[SpyRow].Count;
		else if(class<Rx_Vehicle>(ActiveClass)!=None)
		{
			I = VehicleRows.Find('UnitType',ActiveClass);
			if(I<0)
				I = SpecialRow;
			++VehicleRows[I].Count;
		}
		else
		{
			I = CharacterRows.Find('UnitType',ActiveClass);
			if(I>=0)
				++CharacterRows[I].Count;
		}
	}
}

function DrawOverviewCountTable(float X, float Y, float W, float H,
	string Title, array<OverviewCountRow> Rows, int Columns, int CountRows)
{
	local int I;
	local float S, RowH, RowY, ColumnW, ColumnX;
	local Color C;

	S=OverviewUnit;
	DrawRosterPanel(X,Y,W,H);
	DrawTextAt(Title,X+8*S,Y+4*S,MakeColor(186,218,231,255),0.43*S,0,W-16*S);
	DrawAccent(X+8*S,Y+21*S,W-16*S,FMax(S,1),MakeColor(139,186,205,88));
	RowH=(H-30*S)/CountRows;
	ColumnW=W/Columns;
	if(Columns>1)
		DrawAccent(X+ColumnW,Y+25*S,1,H-30*S,MakeColor(139,186,205,60));
	for(I=0;I<Rows.Length;++I)
	{
		ColumnX=X+(I/CountRows)*ColumnW;
		RowY=Y+25*S+(I%CountRows)*RowH;
		C=Rows[I].Count>0 ? ColorWhite : MakeColor(156,177,190,222);
		DrawTextAt(Rows[I].Label,ColumnX+8*S,RowY,C,RowH/36,0,ColumnW-36*S);
		DrawTextAt(string(Rows[I].Count),ColumnX+ColumnW-8*S,RowY,Rows[I].Count>0 ? NeutralColor : C,RowH/36,2,18*S);
	}
}

// A single strip for each team, shared by Tab, pause and the tactical map.
function DrawBaseStatus(int TeamIndex, array<Rx_Building> Buildings, float X, float Y,
	float W, float H, float S)
{
	local int I, Count;
	local float CellW, StartX, MidY;
	local Rx_TeamInfo Team;
	local Rx_Vehicle Harvester;

	if(W<=0 || H<=0 || RenxHud.WorldInfo.GRI==None)
		return;
	if(TeamIndex<RenxHud.WorldInfo.GRI.Teams.Length)
		Team=Rx_TeamInfo(RenxHud.WorldInfo.GRI.Teams[TeamIndex]);
	for(I=0;I<Buildings.Length;++I)
		if(IsBuildingReady(Buildings[I]))
			++Count;

	S=FMin(S,FMin(H/53,W/340));
	MidY=Y+H*0.5;
	if(Team!=None && Team.bHasHarv)
	{
		Harvester=Team.CurrentHarvester;
		DrawTextAt("HARVESTER",X+W-12*S,MidY-19*S,MakeColor(157,188,202,255),0.40*S,2,69*S);
		DrawTextAt(Harvester==None ? "DOWN" : "ACTIVE",X+W-12*S,MidY-4*S,
			Harvester==None ? NodColor : ColorWhite,0.50*S,2,69*S);
		if(Harvester!=None && Harvester.HealthMax>0)
			DrawBar(X+W-72*S,Round(MidY+15*S),60*S,FMax(1,Round(2*S))+2,
				Harvester.Health,Harvester.HealthMax,MakeColor(110,222,115,255));
		W-=83*S;
	}
	if(Count==0)
		return;

	CellW=FMin(66*S,(W-12*S)/Count);
	StartX=X+(W-CellW*Count)*0.5;
	for(I=0;I<Buildings.Length;++I)
		if(IsBuildingReady(Buildings[I]))
		{
			DrawBuildingStatusCell(Buildings[I],StartX,Y,CellW,H,S);
			StartX+=CellW;
		}
}

function DrawBuildingStatusCell(Rx_Building B, float X, float Y,
	float W, float H, float S)
{
	local float Size, MidX, IconY, BarY, BarH, Gap, HealthPct, ArmorPct;
	local int MaxHealth, MaxArmor;
	local bool bDestroyed, bOffline;
	local Color ArtColor;
	local string StateText;
	local Texture2D StatusTexture;
	local Texture Fallback;

	if(!IsBuildingReady(B) || W<=8 || H<=12)
		return;
	bDestroyed=B.IsDestroyed();
	bOffline=!bDestroyed && Rx_Building_Defense(B)!=None && Rx_Building_Defense(B).bDisabled;
	BarH=FMax(1,Round(2*S));
	Gap=FMax(1,Round(S));
	Size=FMin(44*S,FMin(W-6*S,H-12*S));
	MidX=X+W*0.5;
	IconY=Y+(H-Size-8*S)*0.5;
	BarY=Round(IconY+Size+S);
	ArtColor=ColorWhite;
	if(bOffline)
		ArtColor.A=140;

	StatusTexture=GetBuildingStatusTexture(B);
	if(StatusTexture!=None)
	{
		// The middle half of the SDK image holds the icon. Trim the glow
		// margins and the baked caption so adjacent cells never overlap.
		DrawTextureRegionAspect(StatusTexture,MidX-Size*0.5,IconY,Size,Size,
			0.225,0.225,0.55,0.55,ArtColor);
	}
	else if(B.IconTexture!=None)
	{
		Fallback=B.IconTexture;
		if(Rx_Building_TeamSilo_GDI(B)!=None || Rx_Building_TeamSilo_Nod(B)!=None)
			Fallback=Texture2D'RenXHud.T_Tech_Silo';
		if(bDestroyed)
			ArtColor.A=100;
		DrawTextureAspect(Fallback,MidX-Size*0.5,IconY,Size,Size,ArtColor);
	}
	else
		DrawTextAt(Caps(B.GetBuildingName()),MidX,IconY+Size*0.25,ArtColor,0.37*S,1,W-3*S);

	if(bDestroyed || bOffline)
	{
		StateText=bOffline ? "OFFLINE" : "DESTROYED";
		if(bDestroyed && (B.GetRevivalTime()>0
			|| (B.BuildingInternals!=None && B.BuildingInternals.GetReviveIsAvailable())))
			StateText=B.GetTimerString(B.GetRevivalTime());
		DrawAccent(MidX-W*0.48,BarY-14*S,W*0.96,14*S,MakeColor(6,13,20,222));
		DrawTextAt(StateText,MidX,BarY-14*S,bOffline ? GDIColor : ColorWhite,0.37*S,1,W-3*S);
		if(bDestroyed)
			return;
	}

	// GetMaxHealth includes armor. The Airstrip delegates health and armor
	// to its tower but doesn't override GetTrueMaxHealth itself.
	MaxHealth=Rx_Building_Airstrip(B)!=None ? Rx_Building_Airstrip(B).AirTowerInternals.GetTrueMaxHealth()
		: B.GetTrueMaxHealth();
	MaxArmor=B.GetMaxArmor();
	HealthPct=FClamp(float(B.GetHealth())/Max(1,MaxHealth),0,1);
	ArmorPct=FClamp(float(B.GetArmor())/Max(1,MaxArmor),0,1);
	X=Round(MidX-Size*0.5);
	DrawAccent(X-1,BarY-1,Size+2,(MaxArmor>0 ? 2*BarH+Gap : BarH)+2,MakeColor(0,6,11,230));
	if(MaxArmor>0)
	{
		DrawAccent(X,BarY,Size,BarH,MakeColor(35,64,80,255));
		if(ArmorPct>0)
			DrawAccent(X,BarY,Size*ArmorPct,BarH,ArmorColor);
		BarY+=BarH+Gap;
	}
	DrawAccent(X,BarY,Size,BarH,MakeColor(38,63,54,255));
	if(HealthPct>0)
		DrawAccent(X,BarY,Size*HealthPct,BarH,MakeColor(110,222,115,255));
}

function Texture2D GetBuildingStatusTexture(Rx_Building B)
{
	local bool bDestroyed;

	bDestroyed=B.IsDestroyed();
	// Select the neutral Scoreboard art. The InfoScreen images have the
	// faction tint baked in. Check specialized factories before their bases.
	if(Rx_Building_TeamSilo_GDI(B)!=None || Rx_Building_TeamSilo_Nod(B)!=None)
		return None;
	if(Rx_Building_Helipad_GDI(B)!=None || Rx_Building_Helipad_Nod(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_Helipad_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_Helipad_Active';
	if(Rx_Building_RepairFacility_GDI(B)!=None || Rx_Building_RepairFacility_Nod(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_Repair_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_Repair_Active';
	if(Rx_Building_GDI_Defense(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_AGT_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_AGT_Active';
	if(Rx_Building_Nod_Defense(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_Ob_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_Ob_Active';
	if(Rx_Building_GDI_InfantryFactory(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_Bar_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_Bar_Active';
	if(Rx_Building_Nod_InfantryFactory(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_HoN_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_HoN_Active';
	if(Rx_Building_GDI_VehicleFactory(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_WF_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_WF_Active';
	if(Rx_Building_Nod_VehicleFactory(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_Air_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_Air_Active';
	if(Rx_Building_GDI_MoneyFactory(B)!=None || Rx_Building_Nod_MoneyFactory(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_Ref_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_Ref_Active';
	if(Rx_Building_GDI_PowerFactory(B)!=None || Rx_Building_Nod_PowerFactory(B)!=None)
		return bDestroyed ? Texture2D'RenXScoreboard.T_BuildingIcon_PP_Destroyed'
			: Texture2D'RenXScoreboard.T_BuildingIcon_PP_Active';
	return None;
}

// Keep the whole strip between the minimap and the ammo readout on narrow
// viewports. Preserve a shared baseline for score and building icons.
function float CommandScale()
{
	local float Available, S, Centre;
	local int Count;
	S = GetScale();
	RefreshBuildingCache();
	Centre = Canvas.SizeX*0.5+LayoutHorizontalOffset*S;
	Available = FMin(Centre-10*S,Canvas.SizeX-Centre-(120+LayoutHorizontalSafeZone)*S);
	if(MapRenderer!=None && MapRenderer.MinimapSize>0)
		Available = FMin(Available,Centre-MapRenderer.MinimapX-MapRenderer.MinimapSize-6*S);
	Count = Max(CachedGDIBuildings.Length,CachedNodBuildings.Length);
	return FClamp(Available/(112+32*Count),0.39,S);
}

function DrawBuildingStrip()
{
	local float S, CommandW, CommandX, Y, CellSize, Gap, X;

	S = CommandScale();
	CommandW = 218*S;
	CommandX = (Canvas.SizeX-CommandW)*0.5+LayoutHorizontalOffset*GetScale();
	Y = Canvas.SizeY-34*S-(LayoutVerticalSafeZone-LayoutVerticalOffset)*GetScale();
	CellSize = 30*S;
	Gap = 2*S;
	X = CommandX-Gap-CachedGDIBuildings.Length*(CellSize+Gap);
	DrawNormalBuildingIcons(CachedGDIBuildings,X,Y,CellSize,Gap);
	DrawNormalBuildingIcons(CachedNodBuildings,CommandX+CommandW+Gap,Y,CellSize,Gap);
}

function RefreshBuildingCache()
{
	local Rx_Building B;

	if(bBuildingCacheReady && CachedBuildingWorld==RenxHud.WorldInfo
		&& RenxHud.WorldInfo.TimeSeconds<NextBuildingCacheTime)
		return;
	CachedGDIBuildings.Length=0;
	CachedNodBuildings.Length=0;
	CachedBuildingWorld=RenxHud.WorldInfo;
	foreach RenxHud.WorldInfo.AllActors(class'Rx_Building',B)
	{
		if(!IsBuildingReady(B) || !B.bSignificant || B.GetTeamNum()>TEAM_NOD
			|| Rx_Building_AirTower(B)!=None)
			continue;
		if(B.GetTeamNum()==TEAM_GDI)
			CachedGDIBuildings.AddItem(B);
		else
			CachedNodBuildings.AddItem(B);
	}
	NextBuildingCacheTime=RenxHud.WorldInfo.TimeSeconds+1.0;
	bBuildingCacheReady=true;
}

function DrawNormalBuildingIcons(array<Rx_Building> Buildings, float X, float Y,
	float CellSize, float Gap)
{
	local Rx_Building B;
	local int I;
	local float ArmorPct;
	local Color C;

	for(I=0;I<Buildings.Length;++I)
	{
		B=Buildings[I];
		if(!IsBuildingReady(B))
			continue;
		C=ColorWhite;
		// RenX buildings lose armor before health. The bottom-strip warning is
		// therefore keyed to the first damage stage, not the later health stage.
		ArmorPct=B.GetMaxArmor()>0
			? FClamp(float(B.GetArmor())/B.GetMaxArmor(),0.0,1.0) : 1.0;
		if(B.IsDestroyed())
		{
			C.R=105; C.G=110; C.B=115; C.A=215;
		}
		else if(Rx_Building_Defense(B)!=None && Rx_Building_Defense(B).bDisabled)
			C = MakeColor(160,167,174,209);
		else if(ArmorPct<0.20)
		{
			C.R=255; C.G=55; C.B=45; C.A=255;
		}
		DrawPanel(X+I*(CellSize+Gap),Y,CellSize,CellSize,PanelColor);
		if(B.IconTexture!=None)
			DrawTextureFit(B.IconTexture,X+I*(CellSize+Gap)+CellSize/14,Y+CellSize/14,
				CellSize*0.86,CellSize*0.86,C);
		else
			DrawTextAt(Left(Caps(B.GetBuildingName()),2),
				X+I*(CellSize+Gap)+CellSize*0.5,Y+CellSize*0.23,C,CellSize/74,1,CellSize);
	}
}

function bool IsBuildingReady(Rx_Building B)
{
	if(B==None)
		return false;
	if(Rx_Building_Airstrip(B)!=None)
		return Rx_Building_Airstrip(B).AirTowerInternals!=None;
	return B.BuildingInternals!=None;
}

// A passenger controls a seat pawn. Anchor both maps to its vehicle so
// the hull is drawn once and the passenger's view needle can turn separately.
function Pawn GetMapPawn()
{
	local Pawn P;
	local Rx_VehicleSeatPawn Seat;

	P=GetDisplayPawn();
	Seat=Rx_VehicleSeatPawn(P);
	if(Seat!=None && Seat.MyVehicle!=None)
		return Seat.MyVehicle;
	return P;
}

function Pawn GetDisplayPawn()
{
	local Rx_Controller PC;

	PC = Rx_Controller(RenxHud.PlayerOwner);
	if(PC == None)
		return Pawn(RenxHud.PlayerOwner.ViewTarget);
	if(PC.IsInState('Dead'))
		return None;
	if(PC.IsSpectating() && Pawn(PC.ViewTarget) != None)
		return Pawn(PC.ViewTarget);
	return PC.Pawn;
}

function Rx_PRI GetDisplayPRI()
{
	local Pawn P;

	P = GetDisplayPawn();
	if(P != None && Rx_PRI(P.PlayerReplicationInfo) != None)
		return Rx_PRI(P.PlayerReplicationInfo);
	return Rx_PRI(RenxHud.PlayerOwner.PlayerReplicationInfo);
}

function DrawSpectatorInfo()
{
	local Rx_Controller PC;
	local Pawn ViewedPawn;
	local float S, W, X, Y;
	local string ViewedName, SpectatorHint;

	PC=Rx_Controller(RenxHud.PlayerOwner);
	if(PC==None || !PC.IsSpectating() || PC.IsInState('Dead') ||
		(PC.IsInState('PlayerWaiting') && (PC.PlayerReplicationInfo==None || !PC.PlayerReplicationInfo.bOnlySpectator)))
		return;
	ViewedPawn=Pawn(PC.ViewTarget);
	if(ViewedPawn!=None && ViewedPawn.PlayerReplicationInfo!=None)
		ViewedName=ViewedPawn.PlayerReplicationInfo.GetHumanReadableName();
	else
		ViewedName="FREE CAMERA";
	S=GetScale();
	W=FMin(Canvas.SizeX*0.52,430*S);
	X=(Canvas.SizeX-W)*0.5+LayoutHorizontalOffset*S;
	Y=Canvas.SizeY*0.76+(LayoutVerticalOffset-LayoutVerticalSafeZone)*S;
	DrawPanel(X,Y,W,42*S,PanelColor);
	DrawTextAt("SPECTATING  "$ViewedName,X+W*0.5,Y+6*S,NeutralColor,0.5*S,1);
	if(ViewedPawn==None)
		SpectatorHint = "MOUSE WHEEL   CAMERA SPEED";
	else
		SpectatorHint = "L   TOGGLE ROTATION LOCK      ALT FIRE   FREE CAMERA";
	DrawTextAt(SpectatorHint, X+W*0.5,Y+24*S,ColorWhite,0.34*S,1,W-10*S);
}

// GFx updates the co-op score baseline as the clock crosses each minute.
// Keep it running when a full-screen Canvas view hides the command strip.
function UpdateMatchClock(Rx_GRI GRI)
{
	local int Seconds;
	local Rx_PRI LocalPRI;

	if(GRI==None)
		return;
	Seconds = Max(0,GRI.TimeLimit>0 ? GRI.RemainingTime : GRI.ElapsedTime);
	if(Seconds==LastMatchSecond && MatchClock!="")
		return;
	LastMatchSecond = Seconds;
	MatchClock = TwoDigits(Seconds/3600)$":"$TwoDigits((Seconds/60)%60)$":"$TwoDigits(Seconds%60);
	if(Seconds%60==0)
	{
		LocalPRI = Rx_PRI(RenxHud.PlayerOwner.PlayerReplicationInfo);
		if(LocalPRI!=None)
			LocalPRI.UpdateScoreLastMinutes();
	}
}

function MatchLabels(Rx_GRI GRI, out string GameState, out string TimerText)
{
	TimerText = MatchClock;
	if(GRI.bMatchIsOver)
		GameState="GAME OVER";
	else if(GRI.TimeStatus != "")
		GameState=Caps(GRI.TimeStatus);
	else if(GRI.bMatchHasBegun)
		GameState="ALL OUT WAR";
	else
		GameState="WARMUP";
}

function DrawMatchInfo()
{
	local Rx_GRI GRI;
	local string TimerText, GameState;
	local float S, X, Y, W, H, TeamW;

	GRI = Rx_GRI(RenxHud.WorldInfo.GRI);
	if(GRI == None)
		return;

	S = CommandScale();
	W = 218*S;
	H = 32*S;
	TeamW = 68*S;
	X = (Canvas.SizeX-W)*0.5+LayoutHorizontalOffset*GetScale();
	Y = Canvas.SizeY-35*S-(LayoutVerticalSafeZone-LayoutVerticalOffset)*GetScale();
	DrawPanel(X,Y,W,H,PanelColor);
	DrawAccent(X,Y,TeamW,2*S,GDIColor);
	DrawAccent(X+W-TeamW,Y,TeamW,2*S,NodColor);
	DrawTextureAspect(Texture2D'RenXScoreboard.T_BGLogo_GDI',X+TeamW-26*S,Y+5*S,24*S,24*S,GDIColor);
	DrawTextureAspect(Texture2D'RenXScoreboard.T_BGLogo_Nod',X+W-TeamW+2*S,Y+5*S,24*S,24*S,NodColor);

	MatchLabels(GRI,GameState,TimerText);

	if(GRI.Teams.Length>0 && Rx_TeamInfo(GRI.Teams[0])!=None)
		DrawTextAt(string(Rx_TeamInfo(GRI.Teams[0]).GetDisplayRenScore()),
			X+21*S,Y+2*S,GDIColor,0.50*S,1,41*S);
	if(GRI.Teams.Length>1 && Rx_TeamInfo(GRI.Teams[1])!=None)
		DrawTextAt(string(Rx_TeamInfo(GRI.Teams[1]).GetDisplayRenScore()),
			X+W-21*S,Y+2*S,NodColor,0.50*S,1,41*S);
	RefreshTeamPlayerCounts();
	DrawTextAt(string(CachedTeamPlayerCounts[TEAM_GDI]),X+21*S,Y+18*S,GDIColor,0.36*S,1);
	DrawTextAt(string(CachedTeamPlayerCounts[TEAM_NOD]),X+W-21*S,Y+18*S,NodColor,0.36*S,1);
	DrawTextAt(GameState,X+W*0.5,Y+1*S,ColorWhite,0.40*S,1,W-TeamW*2);
	DrawTextAt(TimerText,X+W*0.5,Y+14*S,ColorWhite,0.52*S,1,W-TeamW*2);
}

function RefreshTeamPlayerCounts()
{
	local PlayerReplicationInfo PRI;

	if(RenxHud.WorldInfo.TimeSeconds<NextTeamCountRefreshTime)
		return;
	CachedTeamPlayerCounts[TEAM_GDI]=0;
	CachedTeamPlayerCounts[TEAM_NOD]=0;
	foreach RenxHud.WorldInfo.GRI.PRIArray(PRI)
	{
		if(Rx_PRI(PRI)!=None && !PRI.bIsSpectator && !Rx_PRI(PRI).bIsScripted
			&& PRI.GetTeamNum()>=TEAM_GDI && PRI.GetTeamNum()<=TEAM_NOD)
			++CachedTeamPlayerCounts[PRI.GetTeamNum()];
	}
	NextTeamCountRefreshTime=RenxHud.WorldInfo.TimeSeconds+0.5;
}

function DrawPersonalScore()
{
	local Rx_PRI PRI;
	local float S, X, Y;

	PRI = Rx_PRI(RenxHud.PlayerOwner.PlayerReplicationInfo);
	if(PRI == None || PRI.bIsSpectator || RenxHud.WorldInfo.GRI == None)
		return;

	RefreshScoreboardCache(Rx_GRI(RenxHud.WorldInfo.GRI));
	if(PlayerPosition == 0)
		return;

	S = GetScale();
	X = Canvas.SizeX - (15 + LayoutHorizontalSafeZone - LayoutHorizontalOffset) * S;
	Y = (12 + LayoutVerticalSafeZone + LayoutVerticalOffset) * S;
	DrawTextAt("GLOBAL RANK", X-85*S, Y, ColorWhite, 0.42*S, 2);
	Digits.Paint(Canvas,CD_PersonalScore,PRI.GetRenScore(),X-20*S,Y,59*S,15*S,ColorWhite,true);
	DrawTextureAspect(Texture2D'RenXScoreboard.T_Icon_Score',X-16*S,Y,16*S,16*S,ColorWhite);
	DrawTextAt("[ "$PlayerPosition$" / "$RankedPlayerCount$" ]", X-85*S, Y+18*S, ColorWhite, 0.40*S, 2);
	DrawTextAt(string(PRI.GetRenKills()), X-58*S, Y+18*S, HealthColor, 0.42*S, 2,28*S);
	DrawTextureAspect(Texture2D'RenXScoreboard.T_Icon_Kills',X-55*S,Y+18*S,14*S,15*S,ColorWhite);
	DrawTextAt(string(PRI.Deaths), X-17*S, Y+18*S, NodColor, 0.42*S, 2,24*S);
	DrawTextureAspect(Texture2D'RenXScoreboard.T_Icon_Deaths',X-14*S,Y+18*S,14*S,15*S,ColorWhite);
}

function DrawHudDataCounters()
{
	local Rx_PRI PRI;
	local Rx_TeamInfo TI;
	local float S, X, Y, RowH, IconW, IconH, ArtworkW, ArtworkH, TextX;

	PRI = GetDisplayPRI();
	if(PRI == None || Rx_TeamInfo(PRI.Team) == None || GetDisplayPawn() == None)
		return;

	TI = Rx_TeamInfo(PRI.Team);
	S = GetScale();
	X = (14 + LayoutHorizontalSafeZone + LayoutHorizontalOffset)*S;
	RowH = 21*S;
	Y = Canvas.SizeY - (294 + LayoutVerticalSafeZone - LayoutVerticalOffset)*S;
	if(MapRenderer != None && MapRenderer.MinimapSize > 0)
	{
		X = MapRenderer.MinimapX;
		Y = MapRenderer.MinimapY - RowH*4 - 19*S;
	}
	IconW = 16*S;
	IconH = RowH;
	ArtworkW = 14*S;
	ArtworkH = 14*S;
	TextX = X + 22*S;
	DrawTextureRegionAspect(ResourceMineIcon,X+1*S+(IconW-ArtworkW)*0.5,
		Y+RowH-IconH+(IconH-ArtworkH)*0.5,ArtworkW,ArtworkH,
		0.3671875,0.2578125,0.26953125,0.484375,ColorWhite);
	DrawTextAt(TI.MineCount$" / "$TI.MineLimit,
		TextX,Y+3*S,ColorWhite,0.48*S,0);
	if(PRI.GetTeamNum()==TEAM_GDI)
		DrawTextureRegionAspect(ResourceVehicleIcons[TEAM_GDI],
			X+1*S+(IconW-ArtworkW)*0.5,Y+RowH+(IconH-ArtworkH)*0.5,
			ArtworkW,ArtworkH,0.2265625,0.2109375,0.55078125,0.5703125,ColorWhite);
	else
		DrawTextureRegionAspect(ResourceVehicleIcons[TEAM_NOD],
			X+1*S+(IconW-ArtworkW)*0.5,Y+RowH+(IconH-ArtworkH)*0.5,
			ArtworkW,ArtworkH,0.2265625,0.1953125,0.55078125,0.609375,ColorWhite);
	DrawTextAt(TI.GetVehicleCount()$" / "$TI.VehicleLimit,
		TextX,Y+RowH+3*S,ColorWhite,0.48*S,0);
	DrawTextAt("$",X+IconW*0.5,Y+RowH*2+1*S,ColorWhite,0.60*S,1);
	DrawTextAt(string(int(PRI.GetCredits())),
		TextX,Y+RowH*2+3*S,ColorWhite,0.48*S,0);
	DrawTextAt("CP",X+IconW*0.5,Y+RowH*3+3*S,ColorWhite,0.46*S,1);
	DrawTextAt(int(TI.GetCommandPoints())$" / "$int(TI.GetMaxCommandPoints()),
		TextX,Y+RowH*3+3*S,ColorWhite,0.48*S,0);
}

function DrawPawnInfo()
{
	local Pawn P;
	local Rx_Pawn Infantry;
	local Rx_Vehicle VehiclePawn;
	local Rx_VehicleSeatPawn SeatPawn;
	local Rx_Vehicle Vehicle;
	local Rx_Vehicle_Weapon VehicleWeapon;
	local Rx_Weapon_Reloadable Reloadable;
	local Rx_Weapon Weapon;
	local Rx_Pawn Driver;
	local Rx_PRI PRI;
	local int Health, MaxHealth, Armor, MaxArmor, Ammo, Reserve;
	local Rx_WeaponAbility HeldAbility;
	local float S, X, Y, W, H, ReloadPct, VitalsRight;
	local string WeaponName;

	WeaponWheelTop=0;
	P = GetDisplayPawn();
	if(P==None || P.Health<=0)
		return;
	PRI = GetDisplayPRI();

	Infantry = Rx_Pawn(P);
	VehiclePawn = Rx_Vehicle(P);
	SeatPawn = Rx_VehicleSeatPawn(P);
	if(VehiclePawn != None)
	{
		Vehicle = VehiclePawn;
		VehicleWeapon=Rx_Vehicle_Weapon(VehiclePawn.Weapon);
	}
	else if(SeatPawn != None)
	{
		Vehicle = Rx_Vehicle(SeatPawn.MyVehicle);
		VehicleWeapon=Rx_Vehicle_Weapon(SeatPawn.MyVehicleWeapon);
	}

	if(Infantry != None)
	{
		Health = Infantry.Health;
		MaxHealth = Infantry.HealthMax;
		Armor = Infantry.Armor;
		MaxArmor = Infantry.ArmorMax;
		Weapon = Rx_Weapon(Infantry.Weapon);
	}
	else if(Vehicle != None)
	{
		Health = Vehicle.Health;
		MaxHealth = Vehicle.HealthMax;
		if(SeatPawn!=None)
			Driver=Rx_Pawn(SeatPawn.Driver);
		else
			Driver=Rx_Pawn(Vehicle.Driver);
		if(Driver!=None)
		{
			Armor=Driver.Health;
			MaxArmor=Driver.HealthMax;
		}
	}

	else
		return;

	S = GetScale();
	W = 150*S;
	H = 150*S;
	X = (MapRenderer != None && MapRenderer.MinimapSize > 0)
		? MapRenderer.MinimapX+MapRenderer.MinimapSize+8*S
		: (12+LayoutHorizontalSafeZone+LayoutHorizontalOffset)*S;
	VitalsRight = X+W+4*S;
	Y = Canvas.SizeY-H-(37+LayoutVerticalSafeZone-LayoutVerticalOffset)*S;
	if(Infantry!=None && RenxHud.WorldInfo.TimeSeconds<BleedUntil)
	{
		if(BleedEffect==1)
			DrawTextAt("BURNING",X+7*S,Y-28*S,MakeColor(255,151,34,255),0.42*S,0);
		else if(BleedEffect==2)
			DrawTextAt("TIBERIUM",X+7*S,Y-28*S,HealthColor,0.42*S,0);
	}
	if(MaxHealth>0 && float(Health)/MaxHealth<0.25)
	{
		Canvas.SetDrawColor(255,35,25,byte(150+80*Abs(Sin(RenxHud.WorldInfo.TimeSeconds*5))));
		Canvas.SetPos(X-2*S,Y-2*S);
		Canvas.DrawBox(W+4*S,H+4*S);
		DrawTextAt("CRITICAL",X+W-6*S,Y-28*S,NodColor,0.42*S,2);
	}
	if(PRI != None)
	{
		DrawVeterancy(PRI,X+8*S,Y+2*S,W-16*S);
		DrawTextAt(GetScoreboardRole(PRI),X+8*S,Y+39*S,ColorWhite,0.39*S,0,W-16*S);
	}
	DrawVital(X+8*S,Y+56*S,W-16*S,Health,MaxHealth,Vehicle!=None ? "VEHICLE" : "HEALTH",true);
	if(MaxArmor>0)
		DrawVital(X+8*S,Y+102*S,W-16*S,Armor,MaxArmor,Vehicle!=None ? "PILOT" : ArmorLabel(Infantry),false);
	if(PRI != None)
	{
		if(PRI.isSpotted())
			DrawTextAt("REVEALED",X+W-6*S,Y-54*S,NodColor,0.38*S,2);
	}

	W = 250*S;
	H = 98*S;
	Y = Canvas.SizeY-H-(12+LayoutVerticalSafeZone-LayoutVerticalOffset)*S;
	X = Canvas.SizeX-W-(12+LayoutHorizontalSafeZone-LayoutHorizontalOffset)*S;
	if(Vehicle!=None)
	{
		DrawVehicleStatus(Vehicle,X,Y,W);
		if(VehicleWeapon!=None)
		{
			DrawVehicleAmmo(VehicleWeapon,X,Y,W);
			if(P==RenxHud.PlayerOwner.Pawn)
				DrawItemHints(None,VehicleWeapon,VitalsRight,X-4*S);
		}
		return;
	}
	if(Weapon==None)
		return;

	WeaponName = Caps(Weapon.GetDisplayName());
	Reloadable = Rx_Weapon_Reloadable(Weapon);
	HeldAbility = Rx_WeaponAbility(Weapon);
	if(HeldAbility!=None)
	{
		Ammo = int(HeldAbility.CurrentCharges);
		Reserve = int(HeldAbility.MaxCharges);
	}
	else if(Reloadable!=None)
	{
		Ammo = Weapon.GetUseableAmmo();
		Reserve = Weapon.GetReserveAmmo();
		if(Reloadable.IsReloading() && Reloadable.currentReloadTime>0)
			ReloadPct = FClamp((RenxHud.WorldInfo.TimeSeconds-Reloadable.reloadBeginTime)
				/Reloadable.currentReloadTime,0,1);
	}
	else
	{
		Ammo = Min(Weapon.GetUseableAmmo(),Max(0,Weapon.AmmoCount));
		Reserve = Weapon.GetReserveAmmo();
	}
	if(Weapon.WeaponIconTexture!=None)
		DrawTextureAspect(Weapon.WeaponIconTexture,X+W-146*S,Y-6*S,138*S,56*S,ColorWhite);
	DrawTextAt(WeaponName,X+W-8*S,Y+47*S,ColorWhite,0.54*S,2,W-12*S);
	DrawAmmoCount(X+W-8*S,Y+70*S,Ammo,Reserve,Weapon.HasInfiniteAmmo());
	if(ReloadPct>0)
	{
		DrawBar(X+W-143*S,Y+98*S,135*S,5*S,ReloadPct,1,AmmoColor);
		DrawTextAt("RELOADING",X+W-8*S,Y+31*S,NeutralColor,0.42*S,2);
	}
	if(P.InvManager!=None)
		DrawWeaponWheel(P,Weapon,X+W-68*S,Y-13*S);
	DrawInventoryCounts(PRI,X,Y,W);
	DrawAbilityStatus(Infantry,X,Y,W);
	if(P==RenxHud.PlayerOwner.Pawn)
		DrawItemHints(Weapon,None,VitalsRight,X-4*S);
}

// The equipped item supplies localized, state-dependent captions and their
// tints. Keep them clear of the permanent inventory, timer and chat editor.
function DrawItemHints(Rx_Weapon Item, Rx_Vehicle_Weapon Mounted, float LeftX, float RightX)
{
	local string First, Second;
	local float X, Y, S, W, H;
	local LinearColor Tint;

	if(bShowLoading || bShowSideMenu || bShowHelp || RenxHud.CanvasNotice!=None ||
		RenxHud.CanvasPrompt!=None || (Item==None && Mounted==None))
		return;
	if(Item!=None)
	{
		if(Pawn(Item.Owner)==None || Pawn(Item.Owner).Controller==None)
			return;
		First = Item.GetWeaponTips();
		Second = Item.GetWeaponSecondaryTips();
	}
	else
	{
		First = Mounted.GetWeaponTips();
		Second = Mounted.GetWeaponSecondaryTips();
	}
	if(First=="" && Second=="")
		return;
	S = FMin(GetScale(),Canvas.SizeX/1050.0);
	W = FMin(Canvas.SizeX*0.37,452*S);
	H = (First!="" && Second!="") ? 43*S : 25*S;
	Y = Canvas.SizeY-43*CommandScale()-H+(LayoutVerticalOffset-LayoutVerticalSafeZone)*GetScale();
	if(RightX-LeftX<175*S)
	{
		// Large safe zones can close the gap between the lower panels entirely.
		Y = Canvas.SizeY-(205+LayoutVerticalSafeZone-LayoutVerticalOffset)*GetScale()-H;
		LeftX = 0;
		RightX = Canvas.SizeX;
	}
	W = FMin(W,RightX-LeftX);
	X = FClamp((Canvas.SizeX-W)*0.5+LayoutHorizontalOffset*GetScale(),LeftX,RightX-W);
	DrawPanel(X,Y,W,H,PanelColor);
	if(First!="")
	{
		Tint = Item!=None ? Item.GetTipsColor() : Mounted.GetTipsColor();
		DrawTextAt(StripMarkup(First),X+W*0.5,Y+3*S,HintColor(Tint),0.49*S,1,W-12*S);
		Y += 18*S;
	}
	if(Second!="")
	{
		Tint = Item!=None ? Item.GetSecondTipsColor() : Mounted.GetSecondTipsColor();
		DrawTextAt(StripMarkup(Second),X+W*0.5,Y+3*S,HintColor(Tint),0.49*S,1,W-12*S);
	}
}

function Color HintColor(LinearColor Tint)
{
	return MakeColor(byte(255*FClamp(Tint.R,0,1)),byte(255*FClamp(Tint.G,0,1)),
		byte(255*FClamp(Tint.B,0,1)),byte(255*FClamp(Tint.A,0,1)));
}

function string ArmorLabel(Rx_Pawn P)
{
	local class<Rx_FamilyInfo> Family;
	if(P!=None)
		Family = class<Rx_FamilyInfo>(P.CurrCharClassInfo);
	if(Family==None)
		return "ARMOR";
	switch(Family.default.armor_type)
	{
		case A_Kevlar: return "KEVLAR";
		case A_Flak: return "FLAK";
		case A_Lazarus: return "LAZARUS";
	}
	return "LIGHT";
}

function DrawVital(float X, float Y, float W, int Value, int Total, string Caption, bool bHealth)
{
	local float S;
	local Color Tint;
	S = GetScale();
	Tint = bHealth ? HealthColor : ColorWhite;
	if(bHealth && Total>0)
	{
		if(Value*10<Total)
			Tint = MakeColor(255,52,42,255);
		else if(Value*2<Total)
			Tint = MakeColor(255,206,40,255);
	}
	if(bHealth)
		Digits.Paint(Canvas,CD_Health,Max(0,Value),X,Y,73*S,23*S,Tint);
	else
		Digits.Paint(Canvas,CD_Armor,Max(0,Value),X,Y,73*S,23*S,Tint);
	DrawTextAt("/ "$Total,X+W,Y-S,Tint,0.40*S,2,W-77*S);
	DrawTextAt(Caption,X+W,Y+11*S,Tint,0.39*S,2,W-77*S);
	DrawSegmentedStatusBar(X,Y+26*S,W,11*S,Value,Total,Tint);
}

function DrawAmmoCount(float X, float Y, int Count, int Reserve, bool bUnlimited)
{
	local float S;
	S = GetScale();
	if(bUnlimited || Reserve>=0)
	{
		if(bUnlimited)
		{
			// The distance-field font has no infinity glyph.
			DrawTextAt("UNLIMITED",X,Y+7*S,AmmoColor,0.40*S,2,58*S);
		}
		else
			Digits.Paint(Canvas,CD_Reserve,Reserve,X,Y+6*S,58*S,16*S,AmmoColor,true);
		DrawTextAt("/",X-67*S,Y+S,AmmoColor,0.66*S,1);
		X -= 78*S;
	}
	Digits.Paint(Canvas,CD_Ammo,Max(0,Count),X,Y,78*S,24*S,AmmoColor,true);
}

function DrawVehicleAmmo(Rx_Vehicle_Weapon Equipped, float X, float Y, float W)
{
	local Rx_Vehicle_MultiWeapon Multi;
	local Rx_Vehicle_Weapon_Reloadable Reloadable;
	local float S, Now, Primary, Secondary;
	local string Caption;
	local int Ammo, Reserve;

	S = GetScale();
	Now = RenxHud.WorldInfo.TimeSeconds;
	Multi = Rx_Vehicle_MultiWeapon(Equipped);
	Reloadable = Rx_Vehicle_Weapon_Reloadable(Equipped);
	Ammo = Equipped.GetUseableAmmo();
	Reserve = Equipped.GetReserveAmmo();
	if(Multi!=None)
	{
		Primary = float(Ammo)/Max(1,Multi.GetMaxAmmoInClip());
		Secondary = float(Multi.GetAltUseableAmmo())/Max(1,Multi.GetMaxAltAmmoInClip());
		if(Multi.PrimaryReloading && Multi.currentPrimaryReloadTime>0)
			Primary = (Now-Multi.primaryReloadBeginTime)/Multi.currentPrimaryReloadTime;
		if(Multi.SecondaryReloading && Multi.currentSecondaryReloadTime>0)
			Secondary = (Now-Multi.secondaryReloadBeginTime)/Multi.currentSecondaryReloadTime;
		DrawTextAt(Caps(Multi.ItemName),X+W-58*S,Y+19*S,ColorWhite,0.47*S,2,W-62*S);
		DrawTextAt(string(Ammo),X+W-7*S,Y+11*S,AmmoColor,0.79*S,2,46*S);
		DrawBar(X+25*S,Y+39*S,W-32*S,5*S,Primary,1,Multi.PrimaryReloading ? NeutralColor : AmmoColor);
		DrawTextAt(Caps(Multi.AltItemName),X+W-58*S,Y+67*S,ColorWhite,0.47*S,2,W-62*S);
		DrawTextAt(string(Multi.GetAltUseableAmmo()),X+W-7*S,Y+59*S,AmmoColor,0.79*S,2,46*S);
		DrawBar(X+25*S,Y+87*S,W-32*S,5*S,Secondary,1,Multi.SecondaryReloading ? NeutralColor : AmmoColor);
		return;
	}
	if(Equipped.PTIconPrimary!=None)
		DrawTextureAspect(Equipped.PTIconPrimary,X+W-128*S,Y,120*S,46*S,ColorWhite);
	DrawTextAt(Caps(Equipped.ItemName),X+W-8*S,Y+48*S,ColorWhite,0.54*S,2,W-12*S);
	Caption = string(Max(0,Ammo));
	if(Reserve>=0 && Reloadable!=None)
		Caption $= " / "$Reserve;
	DrawTextAt(Caption,X+W-8*S,Y+66*S,AmmoColor,0.90*S,2,135*S);
	if(Reloadable!=None && Reloadable.CurrentlyReloading && Reloadable.currentReloadTime>0)
	{
		Primary = (Now-Reloadable.reloadBeginTime)/Reloadable.currentReloadTime;
		DrawBar(X+W-143*S,Y+98*S,135*S,5*S,Primary,1,NeutralColor);
	}
}

function DrawWeaponWheel(Pawn P, Rx_Weapon ActiveWeapon, float CenterX, float BottomY)
{
	local Rx_Weapon WheelWeapon;
	local int I, Index, ActiveIndex, VisibleCount;
	local float S, CellH, IconW, CenterY;
	local Color IconColor;

	if(P==None || P.InvManager==None || ActiveWeapon==None)
		return;
	RefreshWeaponCache(P);
	if(CachedWeapons.Length==0)
		return;
	ActiveIndex = -1;
	for(I=0;I<CachedWeapons.Length;++I)
		if(CachedWeapons[I]==ActiveWeapon)
		{
			ActiveIndex=I;
			break;
		}

	S=GetScale();
	// The equipped weapon is rendered once in the large main block. The
	// vertical carousel contains only the remaining weapons, ordered cyclically
	// after the active item so swapping produces a scrolling/zooming effect.
	VisibleCount=Min(6,CachedWeapons.Length-int(ActiveIndex>=0));
	if(VisibleCount<=0)
		return;
	// These textures include generous transparent margins. Let those
	// overlap, keep each silhouette on a separate baseline and reserve the
	// actual stack height for the optional standings above it.
	CellH=FMin(48*S,(BottomY-60*S)/VisibleCount);
	if(CellH<=0)
		return;
	WeaponWheelTop=BottomY-VisibleCount*CellH;
	for(I=0;I<VisibleCount;++I)
	{
		Index=(ActiveIndex+I+1)%CachedWeapons.Length;
		WheelWeapon=CachedWeapons[Index];
		if(WheelWeapon==None || WheelWeapon.WeaponIconTexture==None)
			continue;
		IconW=FMin((120-I*2)*S,CellH*2.55);
		// Sidearms and equipment occupy only the middle of the same 4:1
		// sheet used for full-length weapons.
		if(Rx_Weapon_Pistol(WheelWeapon)!=None || Rx_Weapon_Grenade(WheelWeapon)!=None
			|| Rx_Weapon_Deployable(WheelWeapon)!=None || Rx_WeaponAbility(WheelWeapon)!=None)
			IconW*=1.25;
		CenterY=BottomY-(I+0.5)*CellH;
		IconColor=ColorWhite;
		IconColor.A=byte(242-I*9);
		if(Rx_Weapon_Grenade(WheelWeapon)!=None || Rx_Weapon_Deployable(WheelWeapon)!=None)
		{
			if(WheelWeapon.AmmoCount<=0)
				IconColor.A=88;
			DrawTextAt(string(Max(0,WheelWeapon.AmmoCount)),CenterX-31*S,CenterY-8*S,
				IconColor,0.46*S,2,24*S);
		}
		DrawTextureAspect(WheelWeapon.WeaponIconTexture,CenterX-IconW*0.5,CenterY-IconW*0.5,
			IconW,IconW,IconColor);
	}
}

function RefreshWeaponCache(Pawn P)
{
	local Inventory Inv;
	local Rx_Weapon Weapon;

	if(P==CachedWeaponOwner && RenxHud.WorldInfo.TimeSeconds<NextWeaponCacheTime)
		return;
	CachedWeaponOwner=P;
	CachedWeapons.Length=0;
	if(P!=None && P.InvManager!=None)
		for(Inv=P.InvManager.InventoryChain;Inv!=None;Inv=Inv.Inventory)
		{
			Weapon=Rx_Weapon(Inv);
			if(Weapon!=None && Weapon.WeaponIconTexture!=None)
				CachedWeapons.AddItem(Weapon);
		}
	NextWeaponCacheTime=RenxHud.WorldInfo.TimeSeconds+0.35;
}

function DrawInventoryCounts(Rx_PRI PRI, float X, float Y, float W)
{
	local float S;
	local string Counts;

	if(PRI==None)
		return;
	S=GetScale();
	if(PRI.ATMineNumber>0) Counts = "AT "$PRI.ATMineNumber;
	if(PRI.RemoteC4Number>0) Counts @= "C4 "$PRI.RemoteC4Number;
	if(PRI.PersonalProxyC4Number>0) Counts @= "PROXY "$PRI.PersonalProxyC4Number;
	if(PRI.DeployedDefenseNumber>0)
		Counts @= "DEF "$PRI.DeployedDefenseNumber$"/"$PRI.DeployedDefenseLimit;
	if(Counts!="")
		DrawTextAt(Counts,X+W-130*S,Y-66*S,NeutralColor,0.41*S,2,152*S);
}

function DrawVeterancy(Rx_PRI PRI, float X, float Y, float W)
{
	local int Rank, NextLevel, PreviousLevel, IconIndex;
	local float S, IconSize, Progress;
	local string VPText;

	Rank=Max(0,PRI.GetVetRank());
	S=GetScale();
	Progress = 1;
	VPText="MAX VP";
	if(Rank<9 && Rank<ArrayCount(class'Rx_Game'.default.VPMilestones))
	{
		NextLevel=class'Rx_Game'.default.VPMilestones[Rank];
		if(Rank>0)
			PreviousLevel=class'Rx_Game'.default.VPMilestones[Rank-1];
		Progress=FClamp((PRI.Veterancy_Points-PreviousLevel)/FMax(1,NextLevel-PreviousLevel),0,1);
		VPText=int(PRI.Veterancy_Points)$" / "$NextLevel$" VP";
	}
	DrawTextAt(VetRankStateName(Rank),X,Y,NeutralColor,0.48*S,0,W-43*S);
	DrawTextAt(VPText,X,Y+18*S,ColorWhite,0.40*S,0,W-43*S);
	IconIndex=Clamp(Rank/3,0,3);
	IconSize=37*S;
	DrawTextureAspect(VetRankTextures[IconIndex],X+W-45*S,Y-S,IconSize,IconSize,ColorWhite);
	DrawAccent(X+W-5*S,Y+3*S,5*S,29*S,MakeColor(52,64,72,216));
	if(Progress>0)
		DrawAccent(X+W-5*S,Y+(32-29*Progress)*S,5*S,29*Progress*S,ColorWhite);
}

function DrawAbilityStatus(Rx_Pawn Infantry, float X, float Y, float W)
{
	local Rx_InventoryManager IM;
	local Rx_Weapon HeldWeapon;
	local Rx_WeaponAbility Ability;
	local float S, Progress, Duration, Remaining;
	local Color TeamColor, IconColor;
	local string Status;
	local bool bReady;

	IM = Rx_InventoryManager(Infantry.InvManager);
	HeldWeapon = Rx_Weapon(Infantry.Weapon);
	if(IM==None)
		return;
	if(Rx_WeaponAbility(HeldWeapon)!=None)
		Ability = Rx_WeaponAbility(HeldWeapon);
	else if(HeldWeapon!=None && HeldWeapon.AttachedWeaponAbility!=None)
		Ability = HeldWeapon.AttachedWeaponAbility;
	else
		Ability = IM.GetIndexedAbility(0);
	if(Ability==None || Ability.MaxCharges<=0 || Ability.Owner==None || !Ability.bShouldBeVisible())
		return;

	// Mirror the two SDK timers. The delay runs before the recharge timer.
	Duration = Ability.RechargeRate*Ability.Vet_RechargeSpeedMult[Clamp(Ability.VRank,0,9)];
	if(Ability.IsTimerActive('RechargeTimer'))
		Remaining = Ability.GetRemainingTimeForTimer('RechargeTimer');
	else if(Ability.IsTimerActive('SetRechargeTimer'))
		Remaining = Duration+Ability.GetRemainingTimeForTimer('SetRechargeTimer');
	bReady = Ability==HeldWeapon || Ability.bCanBeSelected();
	Progress = FClamp(Ability.CurrentCharges/Ability.MaxCharges,0,1);
	if(Ability.bSingleCharge && Remaining>0)
		Progress = 1.0-FClamp(Remaining/FMax(0.01,Duration+Ability.RechargeDelay),0,1);
	if(!bReady && Remaining>0)
		Status = FCeil(Remaining)$"s";
	else if(bReady && Infantry==RenxHud.PlayerOwner.Pawn)
		Status = BoundKey(Ability.AssignedSlot==0 ? "GBA_ToggleAbility" : "GBA_ToggleAltAbility");
	S = GetScale();
	X += W-266*S;
	Y -= 45*S;
	TeamColor = Infantry.GetTeamNum()==TEAM_GDI ? GDIColor : NodColor;
	IconColor = ColorWhite;
	if(!bReady)
		IconColor.A = 135;
	DrawPanel(X,Y,136*S,40*S,PanelColor);
	DrawAccent(X,Y,136*S,2*S,TeamColor);
	if(Ability.WeaponIconTexture!=None)
		DrawTextureAspect(Ability.WeaponIconTexture,X+4*S,Y+5*S,30*S,30*S,IconColor);
	DrawTextAt(Caps(Ability.GetDisplayName()),X+39*S,Y+3*S,ColorWhite,0.35*S,0,92*S);
	DrawTextAt(Status,X+39*S,Y+16*S,NeutralColor,0.41*S,0,52*S);
	DrawTextAt(int(Ability.CurrentCharges)$"/"$int(Ability.MaxCharges),
		X+131*S,Y+16*S,TeamColor,0.41*S,2,38*S);
	DrawBar(X+39*S,Y+32*S,92*S,5*S,Progress,1,TeamColor);
}

function DrawVehicleStatus(Rx_Vehicle Vehicle, float X, float Y, float W)
{
	local int i, Occupied;
	local float S, Stamina;
	local string SeatText, LockText, Key;

	SeatText="";
	for(i=0;i<Vehicle.Seats.Length;++i)
		if(Vehicle.GetSeatPRI(i)!=None)
		{
			++Occupied;
			if(Len(SeatText)<40)
				SeatText$=(SeatText=="" ? "" : ", ")$(i+1)$":"$Vehicle.GetSeatPRI(i).GetHumanReadableName();
		}
	S=GetScale();
	LockText=Vehicle.bDriverLocked ? "LOCKED" : "OPEN";
	if(Vehicle.BoundPRI!=None)
	{
		if(Vehicle.BoundPRI==RenxHud.PlayerOwner.PlayerReplicationInfo)
		{
			Key = BoundKey("GBA_ToggleVehicleLocking");
			if(Key!="")
				LockText = (Vehicle.bDriverLocked ? "UNLOCK " : "LOCK ")$Key;
		}
		else
			LockText @= "BOUND "$Vehicle.BoundPRI.GetHumanReadableName();
	}
	if(Vehicle.bEMPd)
		LockText @= "EMP";
	DrawTextAt("SEATS "$Occupied$"/"$Vehicle.Seats.Length$"  "$LockText,
		X+W-8*S,Y-36*S,NeutralColor,0.44*S,2,W-10*S);
	DrawTextAt(SeatText,X+W-8*S,Y-20*S,ColorWhite,0.39*S,2,W-10*S);
	Stamina = Vehicle.GetStamina();
	if(Stamina>=0)
	{
		DrawTextAt(Caps(Vehicle.GetStaminaName()),X+W-8*S,Y-62*S,ColorWhite,0.37*S,2,W-10*S);
		DrawBar(X+W-140*S,Y-46*S,132*S,5*S,Stamina,100,NeutralColor);
	}
}

function string VetRankName(int Rank)
{
	if(Rank >= 9)
		return "HEROIC";
	if(Rank >= 6)
		return "ELITE";
	if(Rank >= 3)
		return "VETERAN";
	return "RECRUIT";
}

function string VetRankStateName(int Rank)
{
	local string Result;
	local int Stage;

	Result=VetRankName(Rank);
	if(Rank>=9)
		return Result;
	Stage=Rank%3;
	if(Stage==1)
		Result@="I";
	else if(Stage==2)
		Result@="II";
	return Result;
}

// Keep the vote above chat and between host messages and personal rank.
// Use the same geometry for the upper-left text column and the vote card.
function float VoteWidth()
{
	return FMin(Canvas.SizeX*0.45,570*GetScale());
}

function float VoteScale()
{
	return FMin(GetScale(),Canvas.SizeX/1050.0);
}

function float MessageScale()
{
	local float S, MS, Available;
	S = GetScale();
	MS = FMin(S*LayoutMessageScale,Canvas.SizeY/600.0);
	if(MapRenderer!=None && MapRenderer.MinimapSize>0)
	{
		Available = MapRenderer.MinimapY-(116+LayoutVerticalSafeZone+LayoutVerticalOffset)*S;
		MS = FMin(MS,FMax(0.34,Available/312.0));
		if(VoteText!="")
			MS = FMin(MS,FMax(0.34,(Available-65*VoteScale())/260.0));
	}
	return MS;
}

function DrawMessages()
{
	local int I, HostRows, EVARows, ChatRows, KillRows, LinesDrawn;
	local float S, MS, MessageX, HostY, EVAY, ChatY, KillY, MaxMessageWidth, HostWidth;
	local Color C;

	S=GetScale();
	// Fit all four feeds above the resource rows, even at large UI scales.
	MS = MessageScale();
	HostRows=0;
	EVARows=0;
	ChatRows=0;
	KillRows=0;
	MessageX=(14+LayoutHorizontalSafeZone+LayoutHorizontalOffset)*S;
	MaxMessageWidth=Canvas.SizeX-MessageX-(14+LayoutHorizontalSafeZone)*S;
	HostY=(8+LayoutVerticalSafeZone+LayoutVerticalOffset)*S;
	HostWidth = FMin(Canvas.SizeX*0.62,MaxMessageWidth);
	EVAY=HostY+3*17*MS+6*MS;
	if(VoteText!="")
	{
		HostWidth = FMax(1,(Canvas.SizeX-VoteWidth())*0.5-(20+LayoutHorizontalSafeZone)*S);
		EVAY = FMax(EVAY,HostY+65*VoteScale());
	}
	ChatY=EVAY+2*17*MS+7*MS;
	KillY=ChatY+7*17*MS+8*MS;
	for(I=Messages.Length-1;I>=0;--I)
	{
		C=Messages[I].TextColor;
		C.A=byte(FClamp(Messages[I].ExpireTime-RenxHud.WorldInfo.TimeSeconds,0,2)*127.5);
		if(Messages[I].Channel==6 || Messages[I].Channel==5)
		{
			if(HostRows<3)
			{
				LinesDrawn=DrawRichTextMessage(I,MessageX,HostY+HostRows*17*MS,
					HostWidth,C,Messages[I].Channel==5 ? 0.56*MS : 0.48*MS,
					3-HostRows);
				HostRows+=LinesDrawn;
			}
		}
		else if(Messages[I].Channel==2)
		{
			if(EVARows<2)
			{
				LinesDrawn=DrawRichTextMessage(I,MessageX,EVAY+EVARows*17*MS,
					FMin(Canvas.SizeX*0.58,MaxMessageWidth),C,0.46*MS,2-EVARows);
				EVARows+=LinesDrawn;
			}
		}
		else if(Messages[I].Channel==4)
		{
			if(KillRows<5)
			{
				LinesDrawn=DrawRichTextMessage(I,MessageX,KillY+KillRows*17*MS,
					FMin(Canvas.SizeX*0.54,MaxMessageWidth),C,0.46*MS,5-KillRows);
				KillRows+=LinesDrawn;
			}
		}
		else if(ChatRows<7)
		{
			LinesDrawn=DrawRichTextMessage(I,MessageX,ChatY+ChatRows*17*MS,
				FMin(Canvas.SizeX*0.58,MaxMessageWidth),C,0.46*MS,7-ChatRows);
			ChatRows+=LinesDrawn;
		}
	}
}

function int DrawRichTextMessage(int MessageIndex, float X, float Y, float MaxWidth,
	Color BaseColor, float Scale, optional int MaxLines=3)
{
	local string Remaining, Token;
	local int I, SpaceAt, LineCount;
	local float CursorX, XL, YL, S;
	local Color C;

	MaxLines=Max(1,MaxLines);
	if(MessageIndex<0 || MessageIndex>=Messages.Length)
		return 0;
	S = MessageScale();
	Canvas.Font = HUDFont;
	CursorX=X;
	LineCount=0;
	for(I=0; I<Messages[MessageIndex].Runs.Length && LineCount<MaxLines; ++I)
	{
		Remaining=Messages[MessageIndex].Runs[I].Text;
		C=Messages[MessageIndex].Runs[I].TextColor;
		C.A=BaseColor.A;
		// Most color runs fit on one line. Render the complete run in one
		// submission and only fall back to word wrapping for genuinely long
		// spans.
		Canvas.TextSize(Remaining,XL,YL,Scale*TextScale,Scale*TextScale);
		if(CursorX+XL<=X+MaxWidth)
		{
			if(LineCount<MaxLines)
			{
				DrawTextAt(Remaining,CursorX,Y+LineCount*17*S,C,Scale,0);
				CursorX+=XL;
			}
			continue;
		}
		while(Remaining!="" && LineCount<MaxLines)
		{
			SpaceAt=InStr(Remaining," ");
			if(SpaceAt==INDEX_NONE)
			{
				Token=Remaining;
				Remaining="";
			}
			else
			{
				Token=Left(Remaining,SpaceAt+1);
				Remaining=Mid(Remaining,SpaceAt+1);
			}
			Canvas.TextSize(Token,XL,YL,Scale*TextScale,Scale*TextScale);
			if(XL>MaxWidth && Len(Token)>1)
			{
				// A server announcement or name may contain no spaces.
				SpaceAt=Max(1,int(Len(Token)*MaxWidth/FMax(XL,1)));
				Canvas.TextSize(Left(Token,SpaceAt),XL,YL,Scale*TextScale,Scale*TextScale);
				while(XL>MaxWidth && SpaceAt>1)
				{
					--SpaceAt;
					Canvas.TextSize(Left(Token,SpaceAt),XL,YL,Scale*TextScale,Scale*TextScale);
				}
				Remaining=Mid(Token,SpaceAt)$Remaining;
				Token=Left(Token,SpaceAt);
			}
			if(CursorX+XL>X+MaxWidth && CursorX>X)
			{
				CursorX=X;
				++LineCount;
			}
			if(LineCount<MaxLines)
			{
				DrawTextAt(Token,CursorX,Y+LineCount*17*S,C,Scale,0);
				CursorX+=XL;
			}
		}
	}
	return Clamp(LineCount+1,1,MaxLines);
}

function ParseRichText(string Source, Color BaseColor, out array<CanvasTextRun> Runs)
{
	local CanvasTextRun Run;
	local string Tag, Chunk, HexColor;
	local int TagStart, TagEnd, HashAt;
	local Color CurrentColor;
	local array<Color> Parents;

	CurrentColor=BaseColor;
	while(Source!="")
	{
		TagStart=InStr(Source,"<");
		if(TagStart==INDEX_NONE)
		{
			Chunk=DecodeTextEntities(Source);
			Source="";
		}
		else if(TagStart>0)
		{
			Chunk=DecodeTextEntities(Left(Source,TagStart));
			Source=Mid(Source,TagStart);
		}
		else
		{
			TagEnd=InStr(Source,">");
			if(TagEnd==INDEX_NONE)
			{
				Chunk=DecodeTextEntities(Source);
				Source="";
			}
			else
			{
				Tag=Caps(Mid(Source,1,TagEnd-1));
				Source=Mid(Source,TagEnd+1);
				Chunk="";
				if(Left(Tag,5)=="FONT ")
				{
					Parents.AddItem(CurrentColor);
					HashAt=InStr(Tag,"#");
					if(HashAt!=INDEX_NONE)
					{
						HexColor=Mid(Tag,HashAt+1,6);
						CurrentColor=ColorFromMarkup(HexColor,BaseColor.A);
					}
				}
				else if(Tag=="/FONT" && Parents.Length>0)
				{
					CurrentColor=Parents[Parents.Length-1];
					Parents.Length=Parents.Length-1;
				}
				else if(Left(Tag,2)=="BR")
					Chunk=" ";
			}
		}
		if(Chunk!="")
		{
			Run.Text=Chunk;
			Run.TextColor=CurrentColor;
			Runs.AddItem(Run);
		}
	}
}

function Color ColorFromMarkup(string HexColor, byte TextAlpha)
{
	local int I, Nibble, RGB;

	HexColor = Caps(HexColor);
	if(Len(HexColor)!=6)
		return MakeColor(255,255,255,TextAlpha);
	for(I=0; I<6; ++I)
	{
		Nibble = InStr("0123456789ABCDEF",Mid(HexColor,I,1));
		if(Nibble<0)
			return MakeColor(255,255,255,TextAlpha);
		RGB = (RGB<<4) | Nibble;
	}
	return MakeColor(RGB>>16,(RGB>>8)&255,RGB&255,TextAlpha);
}

static function string DecodeTextEntities(string Text)
{
	Text=Repl(Text,"&lt;","<");
	Text=Repl(Text,"&gt;",">");
	Text=Repl(Text,"&#92;","\\");
	Text=Repl(Text,"&quot;","\"");
	Text=Repl(Text,"&#39;","'");
	Text=Repl(Text,"&nbsp;"," ");
	return Repl(Text,"&amp;","&");
}

function DrawVote()
{
	local string Counts;
	local string YesKey, NoKey;
	local float S, W, X, Y;
	local int SecondsLeft, TotalVotes;
	local Rx_PlayerInput RxPI;
	local Color TeamColor;

	if(VoteText == "")
		return;

	S = VoteScale();
	W = VoteWidth();
	X = (Canvas.SizeX-W)*0.5+LayoutHorizontalOffset*GetScale();
	Y = (8+LayoutVerticalSafeZone+LayoutVerticalOffset)*GetScale();
	DrawPanel(X, Y, W, 61*S, PanelColor);
	TeamColor=RenxHud.PlayerOwner.GetTeamNum()==TEAM_GDI ? GDIColor : NodColor;
	DrawAccent(X,Y,W,3*S,TeamColor);
	DrawTextAt("VOTE IN PROGRESS",X+W*0.5,Y+6*S,TeamColor,0.44*S,1);
	DrawTextAt(VoteText, X+W*0.5, Y+22*S, ColorWhite, 0.53*S, 1,W-18*S);
	RxPI=Rx_PlayerInput(RenxHud.PlayerOwner.PlayerInput);
	if(RxPI!=None)
	{
		YesKey=RxPI.GetUDKBindNameFromCommand("voteyes");
		NoKey=RxPI.GetUDKBindNameFromCommand("voteno");
	}
	if(YesKey=="") YesKey="F1";
	if(NoKey=="") NoKey="F2";
	SecondsLeft=Max(0,FCeil(VoteExpireTime-RenxHud.WorldInfo.TimeSeconds));
	Counts="["$YesKey$"] YES "$VoteYes$"    ["$NoKey$"] NO "$VoteNo
		$"    NEEDED "$VoteNeeded$"    "$SecondsLeft$"s";
	DrawTextAt(Counts, X+W*0.5, Y+40*S, NeutralColor, 0.44*S, 1,W-18*S);
	TotalVotes=Max(1,VoteNeeded);
	DrawBar(X+7*S,Y+55*S,(W-16*S)*0.5,3*S,VoteYes,TotalVotes,HealthColor);
	DrawBar(X+W*0.5+1*S,Y+55*S,(W-16*S)*0.5,3*S,VoteNo,TotalVotes,NodColor);
}

// The training level can have several active dummies at the same screen
// position. Show the readout for the one selected by the existing reticle.
function DrawTrainingReadout(Rx_RangeDummy_NoArmour Dummy)
{
	local float X, Y, S, W;
	if(Dummy==None || Dummy.DPS<=0 || Dummy.bDeleteMe || RenxHud.PlayerOwner.Pawn==None)
		return;
	S = FMin(GetScale(),Canvas.SizeX/1000.0);
	W = 174*S;
	X = Canvas.SizeX*0.66;
	Y = Canvas.SizeY*0.42;
	DrawPanel(X,Y,W,85*S,PanelColor);
	DrawAccent(X,Y,W,2*S,NeutralColor);
	DrawTextAt("DPS  "$Round(Dummy.DPS),X+8*S,Y+6*S,ColorWhite,0.5*S,0,W-16*S);
	DrawTextAt("PEAK  "$Round(Dummy.PeakDPS),X+8*S,Y+25*S,ColorWhite,0.5*S,0,W-16*S);
	DrawTextAt("TOTAL  "$Round(Dummy.TotalDamageTaken),X+8*S,Y+44*S,ColorWhite,0.5*S,0,W-16*S);
	DrawTextAt("HITS  "$Dummy.TotalHitsTaken,X+8*S,Y+63*S,ColorWhite,0.5*S,0,W-16*S);
}

function string BoundKey(string Command)
{
	local UDKPlayerInput InputDevice;
	local string Key;
	InputDevice = UDKPlayerInput(RenxHud.PlayerOwner.PlayerInput);
	if(InputDevice!=None)
		Key = InputDevice.GetUDKBindNameFromCommand(Command);
	if(Key=="" || Key ~= "None")
		return "";
	return "["$Caps(class'Rx_HUD_CanvasBindings'.static.CaptionFor(name(Key)))$"]";
}

// Match the stock HUD's polling interval. The targeting component already
// draws its own interaction prompt for the actor under the crosshair.
function string ReadInteractionTip(Rx_Controller PC)
{
	local RxIfc_HasTooltip Source;
	local Actor Target, TouchingActor;
	local Rx_Vehicle Nearby;
	local bool bLabelled;
	local string Text, Key;

	if(PC==None || PC.Pawn==None || PC.Pawn.Health<=0 || PC.bIsInPurchaseTerminal)
		return "";
	if(PC.bDisplayingAirdropReadyMsg)
		return "Vehicle Airdrop Available";
	if(Rx_Pawn(PC.Pawn)==None)
		return "";
	if(RenxHud.ShowBasicTips && Rx_Pawn(PC.Pawn).CanParachute())
	{
		Key = BoundKey("GBA_Jump");
		if(Key!="")
			return "Press "$Key$" to open parachute";
	}
	if(RenxHud.TargetingBox!=None && RenxHud.TargetingBox.TargetedActor!=None)
	{
		Target = Actor(RenxHud.TargetingBox.TargetedActor);
		bLabelled = RenxHud.DrawTargetBox && RenxHud.ShowInteractMessage && RenxHud.TargetingBox.CanInteract();
		Source = RxIfc_HasTooltip(Target);
		if(Source!=None && !Source.TipsRequireTouch() && (!Source.IsBasicTips() || (RenxHud.ShowBasicTips && !bLabelled)))
		{
			Text = Source.GetTooltip(PC);
			if(Text!="")
				return StripMarkup(Text);
		}
	}
	if(PC.bCanAccessPT)
	{
		foreach PC.Pawn.Touching(TouchingActor)
		{
			if(bLabelled && Target==TouchingActor)
				continue;
			Source = RxIfc_HasTooltip(TouchingActor);
			if(Source!=None && (RenxHud.ShowBasicTips || !Source.IsBasicTips()))
			{
				Text = Source.GetTooltip(PC);
				if(Text!="")
					return StripMarkup(Text);
			}
		}
	}
	if(!RenxHud.ShowBasicTips)
		return "";
	Nearby = PC.GetVehicleToDrive(false);
	if(Nearby==None || (bLabelled && Target==Nearby) || RxIfc_Harvester(Nearby)!=None ||
		Rx_Defence(Nearby)!=None || (Nearby.bDriving && Rx_VehRolloutController(Nearby.Controller)==None &&
		(Rx_Vehicle_Air(Nearby)==None || !Rx_Vehicle_Air(Nearby).AnySeatAvailable())))
		return "";
	if(Nearby.bIsInverted && Nearby.bMustBeUpright)
		return Caps(Nearby.GetHumanReadableName())$" is overturned";
	Key = BoundKey("GBA_Use");
	if(Key!="")
		return "Press "$Key$" to enter "$Caps(Nearby.GetHumanReadableName());
	return "";
}

// Projected labels can land under the standings or message feeds. Keep
// the icon on its actor and move the action text only when space is tight.
function bool MoveInteractionPrompt(string Caption, float X, float Y, float Width)
{
	if(Canvas==None || Caption=="")
		return false;
	if(X>=0 && X+Width<=Canvas.SizeX && Y>=0 && Y<Canvas.SizeY*0.96
		&& (!RenxHud.bShowScorePanel || X+Width<Canvas.SizeX*0.59)
		&& (Messages.Length==0 || X>Canvas.SizeX*0.60 || Y>Canvas.SizeY*0.46)
		&& (VoteText=="" || Y>=(10+LayoutVerticalSafeZone+LayoutVerticalOffset)*GetScale()+62*VoteScale()))
		return false;
	TargetPrompt = Caption;
	return true;
}

function DrawTipsAndSubtitles()
{
	local float S;

	S = GetScale();
	if(SubtitleText != "")
		DrawTextAt(SubtitleText, Canvas.SizeX*0.5+LayoutHorizontalOffset*S,
			Canvas.SizeY*0.72+LayoutVerticalOffset*S, ColorWhite, 0.6*S, 1);
	// Startup RPCs can arrive late or miss the final stage on a client.
	if(!RenxHud.PlayerOwner.IsInState('PlayerWaiting') && !RenxHud.PlayerOwner.IsInState('Dead'))
	{
		GameplayTip = "";
		if(InteractionPawn!=RenxHud.PlayerOwner.Pawn || RenxHud.WorldInfo.TimeSeconds>=NextInteractionCheck)
		{
			InteractionPawn = RenxHud.PlayerOwner.Pawn;
			InteractionTip = ReadInteractionTip(Rx_Controller(RenxHud.PlayerOwner));
			NextInteractionCheck = RenxHud.WorldInfo.TimeSeconds+0.15;
		}
		if(!bShowLoading && !bShowSideMenu && !bShowHelp &&
			RenxHud.CanvasPrompt==None && RenxHud.CanvasNotice==None)
		{
			if(TargetPrompt!="")
				DrawTextAt(TargetPrompt,Canvas.SizeX*0.5+LayoutHorizontalOffset*S,
					Canvas.SizeY*0.60+LayoutVerticalOffset*S,HealthColor,0.51*S,1,Canvas.SizeX*0.46);
			if(InteractionTip!="" && InteractionTip!=TargetPrompt)
				DrawTextAt(InteractionTip,Canvas.SizeX*0.5+LayoutHorizontalOffset*S,
					Canvas.SizeY*0.65+LayoutVerticalOffset*S,NeutralColor,0.55*S,1,Canvas.SizeX*0.60);
		}
		return;
	}
	if(GameplayTip != "" && RenxHud.PlayerOwner.PlayerReplicationInfo!=None &&
		!RenxHud.PlayerOwner.PlayerReplicationInfo.bOnlySpectator)
		DrawTextAt(GameplayTip, Canvas.SizeX*0.5+LayoutHorizontalOffset*S,
			Canvas.SizeY*(RenxHud.PlayerOwner.IsInState('Dead') ? 0.32 : 0.82)+LayoutVerticalOffset*S,
			NeutralColor, 0.58*S, 1, Canvas.SizeX*0.72);
}

function DrawCommandHelp(float S, float Y)
{
	local int I;
	local float X, W, H, RowH;
	local string Caption;
	local Color Ink, Fill;

	if(!bShowHelp || HelpLines.Length==0)
		return;
	W = FMin(Canvas.SizeX*0.435,402*S);
	X = Canvas.SizeX-W-(14+LayoutHorizontalSafeZone-LayoutHorizontalOffset)*S;
	Y = FMax(Y,60*S);
	RowH = FMin(22*S,FMax(12*S,(Canvas.SizeY*0.70-Y-37*S)/HelpLines.Length));
	H = RowH*HelpLines.Length+37*S;
	Fill = PanelColor;
	Fill.A = 231;
	DrawPanel(X,Y,W,H,Fill);
	DrawAccent(X,Y,W,2*S,NeutralColor);
	DrawTextAt("HELP",X+10*S,Y+5*S,NeutralColor,0.60*S,0,W-20*S);
	for(I=0; I<HelpLines.Length; ++I)
	{
		Caption = StripMarkup(HelpLines[I]);
		Ink = ColorWhite;
		if(Left(Caption,1)=="+")
		{
			Caption = Mid(Caption,1);
			Ink = NeutralColor;
		}
		DrawTextAt(Caption,X+10*S,Y+31*S+I*RowH,Ink,RowH/39,0,W-20*S);
	}
}

function DrawSideMenu()
{
	local int I, Count, Row;
	local float S, X, Y, W, H, RowH, KeyW, Limit;
	local string Title, Key, Caption;
	local Color C, Ink, KeyColor;
	local bool bSelected, bDisabled;

	if((!bShowSideMenu && !bShowHelp) || RenxHud.PlayerOwner.IsInState('Dead'))
		return;

	S = GetScale();
	Y = (39+LayoutVerticalSafeZone+LayoutVerticalOffset)*S;
	if(VoteText!="")
		Y += 88*S;
	DrawCommandHelp(S,Y);
	if(!bShowSideMenu)
		return;

	Title = "COMMANDS";
	for(I=0; I<MenuOptions.Length; ++I)
	{
		if(MenuOptions[I].Key=="" && MenuOptions[I].Position==0)
			Title = Caps(StripMarkup(MenuOptions[I].Message));
		else if(MenuOptions[I].Message!="")
			++Count;
	}
	if(Count==0)
		return;
	X = (14+LayoutHorizontalSafeZone+LayoutHorizontalOffset)*S;
	W = FMin(Canvas.SizeX*0.435,380*S);
	Limit = Canvas.SizeY*0.61;
	if(MapRenderer!=None && MapRenderer.MinimapSize>0)
		Limit = MapRenderer.MinimapY-110*S;
	RowH = FMin(23*S,FMax(13*S,(Limit-Y-37*S)/Count));
	H = Count*RowH+37*S;
	Y = FMax(Y,FMin(Canvas.SizeY*0.145,Limit-H));
	KeyW = 39*S;
	C = PanelColor;
	C.A = 231;
	DrawPanel(X,Y,W,H,C);
	DrawAccent(X,Y,W,2*S,NeutralColor);
	DrawTextAt(Title,X+10*S,Y+5*S,NeutralColor,0.60*S,0,W-20*S);

	Row = 0;
	for(I=0; I<MenuOptions.Length; ++I)
	{
		Key = MenuOptions[I].Key;
		if((Key=="" && MenuOptions[I].Position==0) || MenuOptions[I].Message=="")
			continue;

		// Vote choices carry prefixes. Commander choices carry the same
		// states in the color transform used by the Scaleform movie.
		bSelected = Left(Key,3)=="-S-" || MenuOptions[I].myCT.multiply.G>1.0;
		bDisabled = Left(Key,3)=="-X-" ||
			(MenuOptions[I].myCT.multiply.G>0 && MenuOptions[I].myCT.multiply.G<0.6);
		if(Left(Key,3)=="-X-" || Left(Key,3)=="-S-")
			Key = Mid(Key,3);
		if(Key=="10")
			Key = "0";
		Caption = StripMarkup(MenuOptions[I].Message);
		if(bSelected && Right(Caption,2)=="<<")
			Caption = Left(Caption,Len(Caption)-2);
		if(bSelected)
			DrawAccent(X+2*S,Y+31*S+Row*RowH,W-4*S,RowH,MakeColor(50,180,146,90));
		else if((Row&1)==0)
			DrawAccent(X+2*S,Y+31*S+Row*RowH,W-4*S,RowH,MakeColor(70,132,151,32));
		Ink = bDisabled ? MakeColor(136,147,155,255) : (bSelected ? NeutralColor : ColorWhite);
		KeyColor = bDisabled ? Ink : NeutralColor;
		DrawTextAt(Key,X+KeyW*0.5,Y+31*S+Row*RowH,KeyColor,RowH/37,1,KeyW-4*S);
		DrawTextAt(Caption,X+KeyW+6*S,Y+31*S+Row*RowH,Ink,RowH/39,0,W-KeyW-14*S);
		++Row;
	}
}

function DrawLoading()
{
	local float S, W, X, Y;

	if(!bShowLoading)
		return;

	S = GetScale();
	W = FMin(Canvas.SizeX*0.55, 430*S);
	X = (Canvas.SizeX-W)*0.5+LayoutHorizontalOffset*S;
	Y = Canvas.SizeY*0.72+LayoutVerticalOffset*S;
	DrawPanel(X, Y, W, 42*S, PanelColor);
	DrawBar(X+10*S, Y+23*S, W-20*S, 9*S, LoadingProgress, 1, NeutralColor);
	DrawTextAt(LoadingText, X+W*0.5, Y+5*S, ColorWhite, 0.5*S, 1);
}

function DrawDamageDirections()
{
	local int I;
	local float Angle, Radius, HalfW, Remaining;
	local Vector2D Center, Outward, Tangent;
	local array<CanvasUVTri> Marker;
	local Color Tint;

	for(I = 0; I < ArrayCount(DamageExpiry); ++I)
	{
		Remaining = DamageExpiry[I] - RenxHud.WorldInfo.TimeSeconds;
		if(Remaining <= 0)
			continue;

		Angle = I * Pi / 4;
		Radius = 70 * GetScale();
		HalfW = Radius * 0.26;
		Center = Vect2D(0.5, 0.5);
		Center.X *= Canvas.SizeX;
		Center.Y *= Canvas.SizeY;
		Outward.X = Sin(Angle);
		Outward.Y = -Cos(Angle);
		Tangent.X = -Outward.Y;
		Tangent.Y = Outward.X;

		Marker.Length = 1;
		Marker[0].V0_Pos = Center + Outward * (Radius + HalfW * 0.54);
		Marker[0].V1_Pos = Center + Outward * Radius + Tangent * HalfW;
		Marker[0].V2_Pos = Center + Outward * Radius - Tangent * HalfW;
		Tint = NodColor;
		Tint.A = byte(245 * FMin(1.0, Remaining * 2.0));
		Canvas.SetDrawColor(Tint.R, Tint.G, Tint.B, Tint.A);
		Canvas.DrawTris(WhiteTexture, Marker, Tint);
	}
}

function DrawPanel(float X, float Y, float W, float H, Color FillColor)
{
	Canvas.SetDrawColor(FillColor.R, FillColor.G, FillColor.B, FillColor.A);
	Canvas.SetPos(X,Y);
	Canvas.DrawRect(W,H);
	// Generic panels should recede into the scene. Team color is applied by
	// the individual widgets; a cyan outline around every surface flattened
	// the entire HUD into one visual layer.
	Canvas.SetDrawColor(PanelBorderColor.R, PanelBorderColor.G, PanelBorderColor.B, PanelBorderColor.A);
	Canvas.SetPos(X,Y);
	Canvas.DrawBox(W,H);
}

function DrawAccent(float X, float Y, float W, float H, Color C)
{
	Canvas.SetDrawColor(C.R,C.G,C.B,C.A);
	Canvas.SetPos(X,Y);
	Canvas.DrawRect(W,H);
}

function DrawTextureFit(Texture T, float X, float Y, float W, float H, Color C)
{
	if(T==None)
		return;
	Canvas.SetDrawColor(C.R,C.G,C.B,C.A);
	Canvas.SetPos(X,Y);
	Canvas.DrawTile(T,W,H,0,0,T.GetSurfaceWidth(),T.GetSurfaceHeight());
}

function DrawTextureAspect(Texture T, float X, float Y, float W, float H, Color C)
{
	local float SourceW, SourceH, DrawScale, DrawW, DrawH;

	if(T==None)
		return;
	SourceW=T.GetSurfaceWidth();
	SourceH=T.GetSurfaceHeight();
	if(SourceW<=0 || SourceH<=0)
		return;
	DrawScale=FMin(W/SourceW,H/SourceH);
	DrawW=SourceW*DrawScale;
	DrawH=SourceH*DrawScale;
	DrawTextureFit(T,X+(W-DrawW)*0.5,Y+(H-DrawH)*0.5,DrawW,DrawH,C);
}

function DrawTextureRegionAspect(Texture T, float X, float Y, float W, float H,
	float U, float V, float UL, float VL, Color C)
{
	local float SourceW, SourceH, RegionW, RegionH, DrawScale, DrawW, DrawH;

	if(T==None || UL<=0 || VL<=0)
		return;
	SourceW=T.GetSurfaceWidth();
	SourceH=T.GetSurfaceHeight();
	if(SourceW<=0 || SourceH<=0)
		return;
	RegionW=SourceW*UL;
	RegionH=SourceH*VL;
	DrawScale=FMin(W/RegionW,H/RegionH);
	DrawW=RegionW*DrawScale;
	DrawH=RegionH*DrawScale;
	Canvas.SetDrawColor(C.R,C.G,C.B,C.A);
	Canvas.SetPos(X+(W-DrawW)*0.5,Y+(H-DrawH)*0.5);
	Canvas.DrawTile(T,DrawW,DrawH,SourceW*U,SourceH*V,RegionW,RegionH);
}

function DrawBar(float X, float Y, float W, float H, float Value, float MaxValue, Color FillColor)
{
	local float Pct;

	Pct = MaxValue > 0 ? FClamp(Value/MaxValue,0,1) : 0.0;
	Canvas.SetDrawColor(10,10,10,210);
	Canvas.SetPos(X,Y);
	Canvas.DrawRect(W,H);
	Canvas.SetDrawColor(FillColor.R,FillColor.G,FillColor.B,FillColor.A);
	Canvas.SetPos(X+1,Y+1);
	Canvas.DrawRect((W-2)*Pct,H-2);
}

function DrawSegmentedStatusBar(float X, float Y, float W, float H,
	float Value, float MaxValue, Color BaseColor)
{
	local int I, FilledSegments, ActiveTriangle, InactiveTriangle;
	local float Pct, Gap, SegmentW, SegmentX, FilledWidth, S;
	local Color ActiveColor, InactiveColor, GlowColor;

	Pct=MaxValue>0 ? FClamp(Value/MaxValue,0,1) : 0.0;
	FilledSegments=Clamp(int(Pct*20.0+0.999),0,20);
	ActiveColor=BaseColor;
	InactiveColor.R=58; InactiveColor.G=62; InactiveColor.B=66; InactiveColor.A=220;
	GlowColor=ActiveColor;
	S=GetScale();
	Gap=2*S;
	SegmentW=(W-Gap*19)/20.0;

	// Glow the complete live portion twice, then draw each of the 20 segments
	// once. This preserves the bleed around the bar while avoiding two extra
	// rectangles for every filled segment.
	if(FilledSegments>0)
	{
		FilledWidth=FilledSegments*SegmentW+(FilledSegments-1)*Gap;
		GlowColor.A=35;
		Canvas.SetDrawColor(GlowColor.R,GlowColor.G,GlowColor.B,GlowColor.A);
		Canvas.SetPos(X-3*S,Y-3*S);
		Canvas.DrawRect(FilledWidth+6*S,H+6*S);
		GlowColor.A=105;
		Canvas.SetDrawColor(GlowColor.R,GlowColor.G,GlowColor.B,GlowColor.A);
		Canvas.SetPos(X-1.5*S,Y-1.5*S);
		Canvas.DrawRect(FilledWidth+3*S,H+3*S);
	}
	if(WhiteTexture==None)
	{
		for(I=0;I<20;++I)
		{
			SegmentX=X+I*(SegmentW+Gap);
			if(I<FilledSegments)
				Canvas.SetDrawColor(ActiveColor.R,ActiveColor.G,ActiveColor.B,ActiveColor.A);
			else
				Canvas.SetDrawColor(InactiveColor.R,InactiveColor.G,InactiveColor.B,InactiveColor.A);
			Canvas.SetPos(SegmentX,Y);
			Canvas.DrawRect(SegmentW,H);
		}
		return;
	}

	ActiveSegmentTriangles.Length=FilledSegments*2;
	InactiveSegmentTriangles.Length=(20-FilledSegments)*2;
	ActiveTriangle=0;
	InactiveTriangle=0;
	for(I=0;I<20;++I)
	{
		SegmentX=X+I*(SegmentW+Gap);
		if(I<FilledSegments)
		{
			SetRectTriangles(ActiveSegmentTriangles,ActiveTriangle,SegmentX,Y,SegmentW,H);
			ActiveTriangle+=2;
		}
		else
		{
			SetRectTriangles(InactiveSegmentTriangles,InactiveTriangle,SegmentX,Y,SegmentW,H);
			InactiveTriangle+=2;
		}
	}
	if(ActiveSegmentTriangles.Length>0)
	{
		Canvas.SetDrawColor(ActiveColor.R,ActiveColor.G,ActiveColor.B,ActiveColor.A);
		Canvas.DrawTris(WhiteTexture,ActiveSegmentTriangles,ActiveColor);
	}
	if(InactiveSegmentTriangles.Length>0)
	{
		Canvas.SetDrawColor(InactiveColor.R,InactiveColor.G,InactiveColor.B,InactiveColor.A);
		Canvas.DrawTris(WhiteTexture,InactiveSegmentTriangles,InactiveColor);
	}
}

function SetRectTriangles(out array<CanvasUVTri> Triangles, int TriangleIndex,
	float X, float Y, float W, float H)
{
	Triangles[TriangleIndex].V0_Pos.X=X;
	Triangles[TriangleIndex].V0_Pos.Y=Y;
	Triangles[TriangleIndex].V1_Pos.X=X+W;
	Triangles[TriangleIndex].V1_Pos.Y=Y;
	Triangles[TriangleIndex].V2_Pos.X=X+W;
	Triangles[TriangleIndex].V2_Pos.Y=Y+H;
	Triangles[TriangleIndex+1].V0_Pos.X=X;
	Triangles[TriangleIndex+1].V0_Pos.Y=Y;
	Triangles[TriangleIndex+1].V1_Pos.X=X+W;
	Triangles[TriangleIndex+1].V1_Pos.Y=Y+H;
	Triangles[TriangleIndex+1].V2_Pos.X=X;
	Triangles[TriangleIndex+1].V2_Pos.Y=Y+H;
}

function DrawTextAt(string Text, float X, float Y, Color TextColor, float Scale, byte Alignment,
	optional float MaxWidth)
{
	local float XL, YL, ScaleX;

	if(Text=="" || Scale<=0 || TextColor.A==0)
		return;
	Canvas.Font = HUDFont;
	Scale *= TextScale;
	ScaleX = Scale;
	if(Alignment!=0 || MaxWidth>0)
	{
		Canvas.TextSize(Text,XL,YL,Scale,Scale);
		if(MaxWidth>0 && XL>MaxWidth)
		{
			if(XL>1.45*MaxWidth && Len(Text)>6)
			{
				Text = Left(Text,Max(2,int(Len(Text)*MaxWidth/XL)-1))$"...";
				Canvas.TextSize(Text,XL,YL,Scale,Scale);
			}
			ScaleX *= FMin(1.0,MaxWidth/FMax(1,XL));
			XL = FMin(MaxWidth,XL);
		}
		if(Alignment==1)
			X -= XL*0.5;
		else if(Alignment==2)
			X -= XL;
	}
	Canvas.SetDrawColor(TextColor.R,TextColor.G,TextColor.B,TextColor.A);
	Canvas.SetPos(Round(X),Round(Y));
	Canvas.DrawText(Text,false,ScaleX,Scale,HUDTextRenderInfo);
}

function float GetScale()
{
	return FClamp(Canvas.SizeY/720.0, 0.62, 1.5)*LayoutGlobalScale;
}

function string TwoDigits(int Value)
{
	return Value < 10 ? "0"$Value : string(Value);
}

static function string StripMarkup(string Source)
{
	local int First, Last;
	local string Result, Tag;

	// Strip the SDK's formatting first. Decoding earlier turns literal
	// angle brackets in names and radio commands into spurious tags.
	First = InStr(Source,"<");
	while(First>=0)
	{
		Result $= Left(Source,First);
		Source = Mid(Source,First);
		Last = InStr(Source,">");
		if(Last<0)
			break;
		Tag = Caps(Mid(Source,1,Last-1));
		if(Left(Tag,2)=="BR")
			Result $= " ";
		else if(Left(Tag,5)!="FONT " && Tag!="/FONT" && Tag!="B" && Tag!="/B"
			&& Tag!="I" && Tag!="/I" && Tag!="U" && Tag!="/U" && Tag!="P" && Tag!="/P")
			Result $= Left(Source,Last+1);
		Source = Mid(Source,Last+1);
		First = InStr(Source,"<");
	}
	return DecodeTextEntities(Result$Source);
}

DefaultProperties
{
	LayoutGlobalScale=1.0
	LayoutMinimapScale=1.0
	LayoutMessageScale=1.0
	LayoutScoreboardScale=1.0
	LayoutOverviewScale=1.0
	LayoutTerrainScale=1.0
	WhiteTexture=Texture2D'EngineResources.WhiteSquareTexture'
	HUDFont=Font'RX_HUD_Canvas.pt_menu.ArenaCondensedBoldDFA'
	PanelColor=(R=4,G=9,B=13,A=196)
	PanelBorderColor=(R=28,G=39,B=45,A=185)
	HealthColor=(R=76,G=190,B=55,A=255)
	ArmorColor=(R=40,G=170,B=230,A=255)
	AmmoColor=(R=245,G=245,B=230,A=255)
	GDIColor=(R=255,G=198,B=0,A=255)
	NodColor=(R=255,G=88,B=75,A=255)
	NeutralColor=(R=80,G=235,B=190,A=255)
	ResourceMineIcon=Texture2D'RX_HUD_Canvas.pt_menu.T_Icon_Weapon_ATMine'
	ResourceVehicleIcons(0)=Texture2D'RX_HUD_Canvas.pt_menu.T_Icon_Vehicles_GDI'
	ResourceVehicleIcons(1)=Texture2D'RX_HUD_Canvas.pt_menu.T_Icon_Vehicles_Nod'
	VetRankTextures(0)=Texture2D'RenXHud.T_Veterancy_Recruit'
	VetRankTextures(1)=Texture2D'RenXHud.T_Veterancy_Veteran'
	VetRankTextures(2)=Texture2D'RenXHud.T_Veterancy_Elite'
	VetRankTextures(3)=Texture2D'RenXHud.T_Veterancy_Heroic'
}
