/** Optional in-game standings. The full scoreboard owns paging and input. */
class Rx_HUD_CanvasScorePanel extends Rx_Hud_Component;

var Rx_HUD_CanvasMain Main;
var Rx_PRI LocalPRI;
var float S, RowH, NextRefresh;
var bool bDetails;
var string Spectators, ScoreKey;

function string PlayerArea(Rx_GRI GRI, Rx_PRI Member)
{
	local Actor Candidate;
	local Pawn MemberPawn;
	local RxIfc_SpotMarker Closest;
	local float Dist, Best;

	// The server only replicates MyTaggedPawn to other clients.
	MemberPawn = Member.GetMyPawn();
	if(MemberPawn==None)
		return "";
	foreach GRI.SpottingArray(Candidate)
	{
		if(Candidate==None || RxIfc_SpotMarker(Candidate)==None)
			continue;
		Dist = VSizeSq(Candidate.Location-MemberPawn.Location);
		if(Closest==None || Dist<Best)
		{
			Best = Dist;
			Closest = RxIfc_SpotMarker(Candidate);
		}
	}
	return Closest==None ? "" : Closest.GetNonHTMLSpotName();
}

function Refresh(Rx_GRI GRI)
{
	local PlayerReplicationInfo PRI;
	local Rx_PRI Member;

	if(RenxHud.WorldInfo.TimeSeconds<NextRefresh && bDetails==RenxHud.bDrawAdditionalPlayerInfo)
		return;
	NextRefresh = RenxHud.WorldInfo.TimeSeconds+1;
	bDetails = RenxHud.bDrawAdditionalPlayerInfo;
	Spectators = "";
	ScoreKey = Main.BoundKey("GBA_ShowScores");
	foreach GRI.PRIArray(PRI)
	{
		Member = Rx_PRI(PRI);
		if(Member==None || Member.bIsScripted)
			continue;
		if(Member.bIsSpectator)
			Spectators $= (Spectators=="" ? "" : ", ")$Member.GetHumanReadableName();
		else if(bDetails && Member.GetTeamNum()==LocalPRI.GetTeamNum())
			Member.SetPawnArea(PlayerArea(GRI,Member));
	}
}

function DrawMember(Rx_PRI Member, int Position, float X, float Y, float W)
{
	local string Caption, Area;
	local Color Tint;
	local float NameWidth;

	if(Member==None)
		return;
	Tint = Member.GetTeamNum()==TEAM_GDI ? Main.GDIColor : Main.NodColor;
	if(Member==LocalPRI)
	{
		Tint = Main.NeutralColor;
		Main.DrawAccent(X+S,Y,W-2*S,RowH,MakeColor(32,135,162,106));
	}
	else if(Member.bIsAFK || Member.bBot)
		Tint.A = Member.bIsAFK ? 135 : 219;
	Caption = Member.GetHumanReadableName();
	if(Member.bIsAFK)
		Caption = "[AFK] "$Caption;
	Main.DrawTextAt(string(Position),X+21*S,Y,Tint,RowH/37,2,18*S);
	Main.DrawTextureAspect(Main.VetRankTextures[Clamp(Member.GetVetRank()/3,0,3)],
		X+30*S-RowH*0.5,Y,RowH,RowH,ColorWhite);
	NameWidth = W-92*S;
	if(bDetails && Member.GetTeamNum()==LocalPRI.GetTeamNum())
	{
		NameWidth = W*0.48-45*S;
		Area = Member.GetPawnArea();
		if(Member.CharClassInfo==class'Rx_FamilyInfo_GDI_Engineer' || Member.CharClassInfo==class'Rx_FamilyInfo_Nod_Engineer')
			Area = "ENG  "$Area;
		else if(Member.CharClassInfo==class'Rx_FamilyInfo_GDI_Hotwire' || Member.CharClassInfo==class'Rx_FamilyInfo_Nod_Technician')
			Area = "ADV ENG  "$Area;
		Main.DrawTextAt(string(int(Member.GetCredits())),X+W*0.58,Y,ColorWhite,RowH/37,2,W*0.1);
		Main.DrawTextAt(Area,X+W*0.60,Y,ColorWhite,RowH/37,0,W*0.40-54*S);
	}
	Main.DrawTextAt(Caption,X+39*S,Y,Tint,RowH/36,0,NameWidth);
	Main.DrawTextAt(string(Member.GetRenScore()),X+W-7*S,Y,ColorWhite,RowH/36,2,43*S);
}

function DrawColumn(float X, float Top, float W, int First, int Rows, int Visible)
{
	local int I, Index;
	local float Y;
	local Color Header;

	Header = Main.NeutralColor;
	Main.DrawTextAt("#",X+12*S,Top+4*S,Header,0.39*S,1);
	Main.DrawTextAt("PLAYER",X+39*S,Top+4*S,Header,0.39*S,0);
	if(bDetails)
	{
		Main.DrawTextAt("$",X+W*0.58,Top+4*S,Header,0.39*S,2);
		Main.DrawTextAt("AREA",X+W*0.60,Top+4*S,Header,0.39*S,0);
	}
	Main.DrawTextAt("SCORE",X+W-7*S,Top+4*S,Header,0.39*S,2);
	Y = Top+20*S;
	for(I=First; I<Min(First+Rows,Visible); ++I)
	{
		// Keep the local rank in the final slot when the list overflows.
		Index = (I==Visible-1 && Main.PlayerPosition>Visible) ? Main.PlayerPosition-1 : I;
		DrawMember(Rx_PRI(Main.CachedSortedPlayers[Index]),Index+1,X,Y,W);
		Y += RowH;
	}
}

function Draw()
{
	local Rx_GRI GRI;
	local float Scale, X, Y, W, Bottom, Top, Available;
	local int Count, Rows, ExtraRows, Limit, Columns, Visible;
	local bool bSingle;
	local string Footer;
	local Color Header, Fill;

	Main = RenxHud.CanvasMain;
	LocalPRI = Rx_PRI(RenxHud.PlayerOwner.PlayerReplicationInfo);
	GRI = Rx_GRI(RenxHud.WorldInfo.GRI);
	if(Main==None || GRI==None || LocalPRI==None || Main.bShowHelp)
		return;
	if(RenxHud.TargetingBox!=None && Rx_RangeDummy_NoArmour(RenxHud.TargetingBox.TargetedActor)!=None)
		return;

	Main.RefreshScoreboardCache(GRI);
	Refresh(GRI);
	bSingle = RenxHud.ScorePanelMode==2;
	Count = bSingle ? int(Main.PlayerPosition>0) : Main.CachedSortedPlayers.Length;
	if(Count==0)
		return;

	// Leave the right edge free for the rank, vote, item wheel and ammo.
	Scale = Main.GetScale();
	S = FMin(Scale,Canvas.SizeX/900.0);
	Top = (54+Main.LayoutVerticalSafeZone+Main.LayoutVerticalOffset)*Scale;
	if(Main.VoteText!="")
		Top = FMax(Top,(9+Main.LayoutVerticalSafeZone+Main.LayoutVerticalOffset)*Scale+66*Main.VoteScale());
	Bottom = Rx_Vehicle(RenxHud.PlayerOwner.Pawn)==None ? 161 : 195;
	Bottom = Canvas.SizeY-(Bottom+Main.LayoutVerticalSafeZone-Main.LayoutVerticalOffset)*Scale;
	if(Main.WeaponWheelTop>0)
		Bottom = FMin(Bottom,Main.WeaponWheelTop-12*Scale);

	// Split only the compact standings. Detailed rows need the extra width
	// for credits and area, and narrow displays need room for the world.
	ExtraRows = int(bDetails)+int(!bSingle && Spectators!="");
	Available = Bottom-Top-25*S;
	if(Available<10*S)
		return;
	Limit = Main.RosterCapacity(Available,S,15)-ExtraRows;
	Columns = (!bDetails && Count>Limit && Canvas.SizeX>=1080*S) ? 2 : 1;
	Rows = Min(Limit,(Count+Columns-1)/Columns);
	if(Rows*Columns<Count)
	{
		--Rows;
		Footer = ScoreKey@"FULL STANDINGS   /   "$Count$" PLAYERS";
		++ExtraRows;
	}
	if(Rows<=0)
		return;

	RowH = FMin(15*S,Available/(Rows+ExtraRows));
	Visible = Min(Count,Rows*Columns);
	W = bDetails ? FMin(435*S,Canvas.SizeX*0.38) : FMin(240*S,Canvas.SizeX*0.28);
	if(Columns==2)
		W = FMin(352*S,Canvas.SizeX*0.30);
	X = Canvas.SizeX-W-(14+Main.LayoutHorizontalSafeZone-Main.LayoutHorizontalOffset)*Scale;
	Header = Main.NeutralColor;
	Fill = Main.PanelColor;
	Fill.A = 231;
	Main.DrawPanel(X,Top,W,25*S+RowH*(Rows+ExtraRows),Fill);
	Main.DrawAccent(X,Top,W,2*S,Header);
	DrawColumn(X,Top,W/Columns,0,Rows,Visible);
	if(Columns==2)
	{
		Main.DrawAccent(X+W*0.5,Top+4*S,1,16*S+Rows*RowH,MakeColor(139,186,205,88));
		DrawColumn(X+W*0.5,Top,W*0.5,Rows,Rows,Visible);
	}
	Y = Top+20*S+Rows*RowH;
	if(Footer!="")
	{
		Main.DrawTextAt(Footer,X+7*S,Y,Header,RowH/38,0,W-14*S);
		Y += RowH;
	}
	if(Spectators!="" && !bSingle)
	{
		Main.DrawTextAt("SPEC  "$Spectators,X+7*S,Y,ColorWhite,RowH/38,0,W-14*S);
		Y += RowH;
	}
	if(bDetails)
		Main.DrawTextAt("YOUR SCORE THIS MINUTE   "$(LocalPRI.GetRenScore()-LocalPRI.ScoreLastMinutes),
			X+7*S,Y,Header,RowH/37,0,W-14*S);
}
