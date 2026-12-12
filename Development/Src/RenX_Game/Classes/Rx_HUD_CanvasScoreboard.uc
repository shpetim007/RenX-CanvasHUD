/** The Tab, pause and post-match screens all use the same live team rows. */
class Rx_HUD_CanvasScoreboard extends Rx_HUD_CanvasView;

struct RosterTotals
{
	var int Score, Kills, Deaths, Vehicles;
	var string Commander;
};

var Rx_HUD_CanvasMain Main;
var Rx_GRI GRI;
var Rx_HUD_CanvasChat Chat;
var int Offset[2], Capacity, TeamSize[2], FirstMap, MapFocus, ChosenMap, MapCount;
var bool bResults, bInPause;
var Texture2D TeamLogo[2], CommanderArt[2];

function string Clock(int Seconds)
{
	Seconds = Max(0,Seconds);
	return (Seconds>=3600 ? string(Seconds/3600)$":" : "")
		$Right("0"$string((Seconds/60)%60),2)$":"$Right("0"$string(Seconds%60),2);
}

function string MapTitle(string MapName)
{
	local int I;

	I = InStr(MapName,"?");
	if(I >= 0)
		MapName = Left(MapName,I);
	I = InStr(MapName,"-");
	if(I >= 0)
		MapName = Mid(MapName,I+1);
	return Caps(Repl(MapName,"_"," "));
}

function Render(bool bPause)
{
	local string Server, Title;
	local float TeamY, TeamH, Margin, Gap, TeamW, RowH, Scale, SafeX, SafeY;
	local string ScoreKey;
	local Color C;
	local int I, TeamIndex, VisibleRows;
	local Rx_PRI PRI;
	local RosterTotals Totals[2];

	Main = RenxHud.CanvasMain;
	GRI = Rx_GRI(RenxHud.WorldInfo.GRI);
	if(Main == None || PC == None || GRI == None)
		return;

	bResults = GRI.bMatchIsOver && !bPause;
	bInPause = bPause;
	if(!bPause)
	{
		SafeX = FMax(0,Main.LayoutHorizontalSafeZone);
		SafeY = FMax(0,Main.LayoutVerticalSafeZone);
		Scale = FClamp(Main.LayoutScoreboardScale*Main.LayoutGlobalScale,0.6,1.0);
		Scale = FMin(Scale,FMin(1366/(1310+2*SafeX),768/(732+2*SafeY)));
		SetViewScale(Scale,Main.LayoutHorizontalOffset,Main.LayoutVerticalOffset);
		// Only results own the entire screen. Holding Tab leaves the world
		// visible around and between the two translucent rosters.
		if(bResults)
		{
			Cover(MakeColor(0,4,9,248));
			Picture(TeamLogo[0],0,141,670,530,true,0.10);
			Picture(TeamLogo[1],696,141,670,530,true,0.10);
		}
	}
	BeginView();
	Main.RefreshScoreboardCache(GRI);
	Main.RefreshBuildingCache();
	Server = PC.WorldInfo.NetMode == NM_Standalone ? "SKIRMISH" : GRI.ServerName;
	Title = GRI.TimeStatus;
	if(Title == "")
		Title = "Renegade X";

	Margin = bResults ? 196 : 50;
	Gap = bResults ? 14 : (bPause ? 24 : 68);
	TeamW = (1366-2*Margin-Gap)*0.5;
	TeamY = bResults ? 75 : (bPause ? 129 : 82);
	TeamH = bResults ? 426 : (bPause ? 454 : 585);
	if(bResults)
	{
		Label(Server,36,22,395,29,Ink);
		Label(MapTitle(PC.WorldInfo.GetMapName(true))$"   /   "$Clock(GRI.ElapsedTime),
			946,22,384,29,Ink,2);
		C = GRI.WinnerTeamNum == TEAM_GDI ? Main.GDIColor : (GRI.WinnerTeamNum == TEAM_NOD ? Main.NodColor : Ink);
		Title = GRI.WinnerTeamNum == TEAM_GDI ? "GDI VICTORY" : (GRI.WinnerTeamNum == TEAM_NOD ? "NOD VICTORY" : "MATCH OVER");
		Label(Title,445,5,476,38,C,1);
		Label(class'Rx_HUD_CanvasMain'.static.StripMarkup(GRI.WinnerReason),445,43,476,23,Ink,1);
	}
	else if(!bPause)
	{
		Label(Server,Margin,44,400,23,Bright);
		Label(Caps(Title)$"    /    "$Main.MatchClock,475,38,416,30,Bright,1);
		Label(MapTitle(PC.WorldInfo.GetMapName(true))$"    /    "$Clock(GRI.ElapsedTime),
			916,44,400,23,Bright,2);
	}

	Capacity = Max(1,int((TeamH-90)/17.0));
	// Count both teams before drawing either side so ranks line up across
	// unequal teams. Totals always include rows outside the current page.
	TeamSize[0] = 0;
	TeamSize[1] = 0;
	for(I=0; I<Main.CachedSortedPlayers.Length; ++I)
	{
		PRI = Rx_PRI(Main.CachedSortedPlayers[I]);
		if(PRI==None)
			continue;
		TeamIndex = PRI.GetTeamNum();
		if(TeamIndex<0 || TeamIndex>1)
			continue;
		++TeamSize[TeamIndex];
		if(PRI.bIsCommander)
			Totals[TeamIndex].Commander = PRI.GetHumanReadableName();
		Totals[TeamIndex].Score += PRI.GetRenScore();
		Totals[TeamIndex].Kills += PRI.GetRenKills();
		Totals[TeamIndex].Deaths += PRI.Deaths;
		Totals[TeamIndex].Vehicles += PRI.GetVehicleKills();
	}
	VisibleRows = Clamp(Max(TeamSize[0],TeamSize[1]),1,Capacity);
	RowH = FMin(23,(TeamH-90)/VisibleRows);
	if(!bResults)
		TeamH = 90+RowH*VisibleRows;
	for(I=0; I<2; ++I)
		DrawTeam(I,Margin+I*(TeamW+Gap),TeamY,TeamW,TeamH,RowH,Totals[I]);

	if(bResults)
	{
		if(Chat == None)
			Chat = new class'Rx_HUD_CanvasChat';
		Chat.Update(0,RenxHud);
		Chat.SetViewScale(Scale,Main.LayoutHorizontalOffset,Main.LayoutVerticalOffset);
		Chat.Render(196,515,645,227,true);
		DrawMapVote(851,515,319,227);
		DrawCursor();
	}
	else
	{
		if(!bPause)
		{
			ScoreKey=Main.BoundKey("GBA_ShowScores");
			if(ScoreKey!="")
				Label("RELEASE  "$ScoreKey$"  TO CLOSE",Margin,TeamY+TeamH+79,310,17,Ink);
		}
		if(TeamSize[0]>Capacity || TeamSize[1]>Capacity)
			Label("PGUP / PGDN    SCROLL ROSTERS",448,TeamY+TeamH+79,470,17,Ink,1);
	}
}

function DrawTeam(int TeamIndex, float X, float Y, float W, float H, float RowH, RosterTotals Totals)
{
	local int I, PlayerCount, Row, RankIndex;
	local float TextH, RowY, TextY, NameW;
	local Rx_PRI PRI;
	local Color C, RowC;
	local string NameText, TeamName;
	local bool bLocal, bShowRole;

	C = TeamIndex == TEAM_GDI ? Main.GDIColor : Main.NodColor;
	TeamName = TeamIndex == TEAM_GDI ? "GDI" : "NOD";
	PlayerCount = TeamSize[TeamIndex];
	Offset[TeamIndex] = Clamp(Offset[TeamIndex],0,Max(0,PlayerCount-Capacity));
	TextH = FMin(20,RowH-1);
	bShowRole = !bResults && (TeamIndex==PC.GetTeamNum()
		|| (PC.PlayerReplicationInfo!=None && PC.PlayerReplicationInfo.bOnlySpectator));
	NameW = W*(bShowRole ? 0.34 : 0.51)-49;

	// Compact headers keep the faction and objective score prominent. The
	// background ends at the last shared row instead of filling empty space.
	Rect(X,Y,W,38,MakeColor(3,13,21,184));
	Main.DrawTextureAspect(TeamLogo[TeamIndex],LeftEdge+(X+10)*Unit,TopEdge+(Y+5)*Unit,28*Unit,28*Unit,C);
	Label(TeamName,X+47,Y+4,74,29,C);
	Label(PlayerCount$(PlayerCount==1 ? " PLAYER" : " PLAYERS"),X+122,Y+10,W*0.38,18,Ink);
	Label(Main.GetTeamScore(GRI,TeamIndex),X+W*0.63,Y+3,W*0.37-13,31,C,2);
	Rect(X,Y+38,W,22,MakeColor(17,40,54,183));
	Label("#",X+4,Y+40,22,17,Dim,1);
	Label("PLAYER",X+49,Y+40,NameW,17,Dim);
	if(bShowRole)
		Label("ROLE",X+W*0.35,Y+40,W*0.16,17,Dim);
	Columns(X,Y+40,W,17,"SCORE","K","D","VEH","PING",Dim);

	Rect(X,Y+60,W,H-88,MakeColor(1,9,16,(bInPause || bResults) ? 169 : 118));
	PlayerCount = 0;
	Row = 0;
	for(I=0; I<Main.CachedSortedPlayers.Length && Row<Capacity; ++I)
	{
		PRI = Rx_PRI(Main.CachedSortedPlayers[I]);
		if(PRI == None || PRI.GetTeamNum() != TeamIndex)
			continue;
		++PlayerCount;
		if(PlayerCount <= Offset[TeamIndex])
			continue;
		RowY = Y+61+Row*RowH;
		TextY = RowY+(RowH-TextH)*0.5;
		bLocal = PRI == PC.PlayerReplicationInfo;
		RowC = bLocal ? Main.NeutralColor : (PRI.bIsCommander ? C :
			(PRI.bIsAFK ? DisabledInk : (PRI.bBot ? MakeColor(206,219,227,255) : Bright)));
		if(bLocal)
		{
			Rect(X,RowY,W,RowH,MakeColor(19,107,103,134));
			Rect(X,RowY,3,RowH,Main.NeutralColor);
		}
		else if((Row%2)==1)
			Rect(X,RowY,W,RowH,MakeColor(105,160,193,21));

		Label(PlayerCount,X+3,TextY,23,TextH,RowC,1);
		RankIndex = Clamp(PRI.VRank/3,0,3);
		Picture(Main.VetRankTextures[RankIndex],X+35-RowH*0.62,RowY-RowH*0.12,RowH*1.24,RowH*1.24,true);
		NameText = (PRI.bIsCommander ? "[C] " : (PRI.bIsAFK ? "[AFK] " : "")) $ PRI.GetHumanReadableName();
		Label(NameText,X+49,TextY,NameW,TextH,RowC);
		if(bShowRole)
			Label(Main.GetScoreboardRole(PRI),X+W*0.35,TextY+1,W*0.165,TextH*0.87,Ink);
		Columns(X,TextY,W,TextH,string(PRI.GetRenScore()),string(PRI.GetRenKills()),string(PRI.Deaths),
			string(PRI.GetVehicleKills()),PRI.bBot ? "-" : string(PRI.Ping*4),RowC);
		++Row;
	}
	if(TeamSize[TeamIndex]>Capacity)
	{
		ScrollBar(X+W-10,Y+61,H-90,TeamSize[TeamIndex],Capacity,Offset[TeamIndex]);
		if(bResults || bInPause)
			Region(TeamIndex==0 ? 'TeamScrollGDI' : 'TeamScrollNod',TeamIndex,X+W-13,Y+61,14,H-90);
	}

	Rect(X,Y+H-28,W,28,MakeColor(9,27,37,182));
	Rect(X,Y+H-28,W,1,MakeColor(166,210,224,66));
	Label("TOTAL",X+11,Y+H-23,80,18,Ink);
	if(TeamSize[TeamIndex]>Capacity)
		Label((Offset[TeamIndex]+1)$"-"$(Offset[TeamIndex]+Row)$" / "$TeamSize[TeamIndex],
			X+94,Y+H-23,W*0.28,18,Dim);
	Columns(X,Y+H-24,W,20,string(Totals.Score),string(Totals.Kills),string(Totals.Deaths),string(Totals.Vehicles),"",C);

	if(bResults)
		DrawAwards(TeamIndex,TeamIndex == 0 ? 31 : 1181,Y,154,Totals.Commander,C);
	if(TeamIndex == 0)
		DrawBase(TeamIndex,Main.CachedGDIBuildings,C,X,Y+H+6,W);
	else
		DrawBase(TeamIndex,Main.CachedNodBuildings,C,X,Y+H+6,W);
}

function Columns(float X, float Y, float W, float H, string Score, string Kills, string Deaths,
	string Vehicles, string Ping, Color C)
{
	Label(Score,X+W*0.53,Y,W*0.109,H,C,2);
	Label(Kills,X+W*0.65,Y,W*0.066,H,MakeColor(150,229,183,255),2);
	Label(Deaths,X+W*0.73,Y,W*0.066,H,MakeColor(255,164,160,255),2);
	Label(Vehicles,X+W*0.81,Y,W*0.066,H,C,2);
	Label(Ping,X+W*0.89,Y,W*0.08,H,Ink,2);
}

function DrawAwards(int TeamIndex, float X, float Y, float W, string Commander, Color C)
{
	Award(X,Y,W,"COMMANDER",Commander,C,CommanderArt[TeamIndex]);
	Award(X,Y+54,W,"MVP",GRI.MVP[TeamIndex],C,Texture2D'RenXScoreboard.RenXScoreboard_IEE');
	Award(X,Y+108,W,"BEST OFFENCE",GRI.BestOP[TeamIndex],C,Texture2D'RenXScoreboard.RenXScoreboard_IED');
	Award(X,Y+162,W,"BEST DEFENCE",GRI.BestDP[TeamIndex],C,Texture2D'RenXScoreboard.RenXScoreboard_IEB');
	Award(X,Y+216,W,"BEST SUPPORT",GRI.BestSP[TeamIndex],C,Texture2D'RenXScoreboard.RenXScoreboard_IEC');
}

function Award(float X, float Y, float W, string Title, string Person, Color C, Texture2D Art)
{
	Picture(Texture2D'RenXScoreboard.RenXScoreboard_IE7',X,Y,W,50);
	Picture(Art,X-2,Y-1,W+4,50);
	Label(Title,X+23,Y+3,W-46,18,Ink,1,0.81);
	Label(Person == "" ? "-" : class'Rx_HUD_CanvasMain'.static.StripMarkup(Person),X+24,Y+21,W-48,24,C,1);
}

function DrawBase(int TeamIndex, array<Rx_Building> Buildings, Color C, float X, float Y, float W)
{
	local int I, Alive, Count, ColumnsPerRow;
	local float H, CellH, CellW;
	local Rx_TeamInfo Team;
	local string StateText;

	if(!bResults)
	{
		Rect(X,Y,W,64,MakeColor(3,13,21,bInPause ? 175 : 133));
		Main.DrawBaseStatus(TeamIndex,Buildings,LeftEdge+X*Unit,TopEdge+Y*Unit,W*Unit,64*Unit,Unit);
		return;
	}

	// Results retain the side columns so chat and the ballot stay clear.
	W = 154;
	X = TeamIndex == 0 ? 30.0 : 1336-W;
	Y = 358;
	H = 384;
	ColumnsPerRow = 2;
	CellW = W/ColumnsPerRow;
	CellH = FMin(76,(H-67)/Max(1,(Buildings.Length+ColumnsPerRow-1)/ColumnsPerRow));
	Canvas.Font = Main.HUDFont;
	for(I=0; I<Buildings.Length; ++I)
	{
		if(!Main.IsBuildingReady(Buildings[I]))
			continue;
		++Count;
		if(!Buildings[I].IsDestroyed())
			++Alive;
		Main.DrawBuildingStatusCell(Buildings[I],LeftEdge+(X+(I%ColumnsPerRow)*CellW)*Unit,
			TopEdge+(Y+I/ColumnsPerRow*CellH)*Unit,(CellW-3)*Unit,(CellH-3)*Unit,Unit);
	}
	Canvas.Font = MenuFont;
	Label("BASE  "$Alive$"/"$Count,X,Y+H-62,W,20,C,1);
	if(TeamIndex<GRI.Teams.Length)
		Team = Rx_TeamInfo(GRI.Teams[TeamIndex]);
	if(Team != None && Team.bHasHarv)
	{
		StateText = Team.CurrentHarvester == None ? "DOWN" : "ACTIVE";
		Label("HARVESTER",X,Y+H-41,W,18,Dim,1);
		Label(StateText,X,Y+H-22,W,19,Ink,1);
	}
}

function DrawMapVote(float X, float Y, float W, float H)
{
	local int I, Index, Leader, Seconds;
	local string Heading, NextTitle;
	local bool bOpen, bHover;
	Panel(X,Y,W,H);
	// Only the map strings and counts replicate. The server can fill all
	// nine slots while a client's local MapVotesSize still defaults to eight.
	MapCount = 0;
	Leader = -1;
	NextTitle = GRI.NextMap;
	while(NextTitle=="" && MapCount<ArrayCount(GRI.MapVoteList) && GRI.MapVoteList[MapCount]!="")
	{
		if(GRI.MapVotes[MapCount]>0 && (Leader<0 || GRI.MapVotes[MapCount]>GRI.MapVotes[Leader]))
			Leader = MapCount;
		++MapCount;
	}
	if(NextTitle == "" && Leader >= 0 && Leader < MapCount)
		NextTitle = GRI.MapVoteList[Leader];
	Seconds = FCeil(GRI.RenEndTime-PC.WorldInfo.RealTimeSeconds);
	bOpen = CanVote();
	if(!GRI.GetMapVoteStarted())
		Heading = "AWAITING ORGANIZER";
	else if(Seconds <= 0)
		Heading = "LOADING MAP...";
	else
		Heading = "NEXT ROUND   " $ Clock(Seconds);
	Label(Heading,X+10,Y+5,W-20,25,(Seconds<=10 && GRI.GetMapVoteStarted()) ? SelectedInk : Ink);
	Label(NextTitle == "" ? (bOpen ? "VOTE FOR A MAP" : "MAP ROTATION") : "NEXT   "$MapTitle(NextTitle),
		X+10,Y+32,W-20,21,Bright);
	MapFocus = Clamp(MapFocus,0,Max(0,MapCount-1));
	FirstMap = ScrollTo(FirstMap,MapFocus,MapCount,6);
	for(I=0; I<6 && I+FirstMap<MapCount; ++I)
	{
		Index = I+FirstMap;
		bHover = bOpen && Region('MapVote',Index,X+6,Y+58+I*27,W-20,27);
		if(Index == ChosenMap || bHover || Index == MapFocus)
			Rect(X+6,Y+58+I*27,W-20,26,Highlight);
		Label(GRI.MapVotes[Index],X+12,Y+59+I*27,33,22,Ink,2);
		Label((Index == ChosenMap ? "> " : "")$MapTitle(GRI.MapVoteList[Index]),
			X+59,Y+59+I*27,W-82,22,Index == ChosenMap ? Main.HealthColor : Ink);
	}
	if(MapCount>6)
	{
		ScrollBar(X+W-13,Y+58,162,MapCount,6,FirstMap);
		Region('MapScroll',0,X+W-17,Y+58,17,162);
	}
}

function bool CanVote()
{
	return bResults && GRI != None && GRI.NextMap == "" && GRI.GetMapVoteStarted()
		&& GRI.RenEndTime > PC.WorldInfo.RealTimeSeconds && MapCount>0;
}

function Vote(int Index)
{
	if(!CanVote() || Index < 0 || Index >= MapCount || GRI.MapVoteList[Index] == "")
		return;
	MapFocus = Index;
	ChosenMap = Index;
	PC.VoteForMap(Index);
}

function bool HandleKey(name Key)
{
	local int Delta;
	if(bResults && Chat != None)
	{
		if(Chat.bEditing || Key == 'Enter' || (PointerX<851 && PointerY>=515 && (Key=='MouseScrollDown' || Key=='MouseScrollUp')))
			return Chat.HandleKey(Key);
		if(Key=='Home' || Key=='End')
		{
			MapFocus = Key=='Home' ? 0 : Max(0,MapCount-1);
			return true;
		}
		if(Key=='Up' || Key=='Down' || (PointerY>=515 && (Key=='MouseScrollDown' || Key=='MouseScrollUp')))
		{
			MapFocus = Clamp(MapFocus+((Key=='Up' || Key=='MouseScrollUp') ? -1 : 1),0,Max(0,MapCount-1));
			return true;
		}
		if(Key=='SpaceBar' || Key=='XboxTypeS_A')
		{
			Vote(MapFocus);
			return true;
		}
	}
	if(Key=='PageUp' || Key=='PageDown' || Key=='MouseScrollUp' || Key=='MouseScrollDown')
	{
		Delta = (Key=='PageUp' || Key=='PageDown') ? Capacity : 3;
		if(Key=='PageUp' || Key=='MouseScrollUp')
			Delta = -Delta;
		Offset[0] = Clamp(Offset[0]+Delta,0,Max(0,TeamSize[0]-Capacity));
		Offset[1] = Clamp(Offset[1]+Delta,0,Max(0,TeamSize[1]-Capacity));
		return true;
	}
	return false;
}

function bool Click(int MX, int MY)
{
	local name Action;
	local int Index;
	if(Pick(MX,MY,Action,Index))
	{
		switch(Action)
		{
			case 'TeamScrollGDI': case 'TeamScrollNod':
				Offset[Index] = ScrollPosition(Action,TeamSize[Index],Capacity);
				return true;
			case 'MapScroll':
				FirstMap = ScrollPosition(Action,MapCount,6);
				MapFocus = Clamp(MapFocus,FirstMap,FirstMap+5);
				return true;
			case 'MapVote':
				Vote(Index);
				return true;
		}
	}
	return bResults && Chat != None && Chat.Click(MX,MY);
}

defaultproperties
{
	TeamLogo(0)=Texture2D'RenXScoreboard.T_BGLogo_GDI'
	TeamLogo(1)=Texture2D'RenXScoreboard.T_BGLogo_Nod'
	CommanderArt(0)=Texture2D'RenXScoreboard.RenXScoreboard_IEA'
	CommanderArt(1)=Texture2D'RenXScoreboard.RenXScoreboard_I100'
	ChosenMap=-1
}
