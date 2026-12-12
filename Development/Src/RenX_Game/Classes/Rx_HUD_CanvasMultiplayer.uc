/** Uses the SDK's HTTP server list and LAN beacons. All filtering and sorting
 * is local. Keep the selected endpoint stable as ping responses arrive. */
class Rx_HUD_CanvasMultiplayer extends Rx_HUD_CanvasForm config(Menu);

const PageRows=6;

struct MapEntry
{
	var string PackageName, Title;
	var Texture2D Art;
};

var Rx_Game Game;
var Rx_HUD_CanvasConnection Connection;
var Rx_HUD_CanvasHost HostMenu;
var array<int> VisibleServers;
var array<MapEntry> MapImages;
var array<string> MapChoices, ModeChoices;
var config array<string> Favourites;
var bool bLAN, bActive, bFilters, bHosting, bPending, bFailed, bReverse;
var int ServerIndex, First, SortColumn, KnownCount;
var int CapacityFilter, SlotsFilter, PasswordFilter, RankedFilter, RegionFilter;
var bool bFavouritesOnly, bInstalled;
var string MapFilter, ModeFilter, Address, LastClick;
var float LastClickTime, QueryTime;
var Texture2D Star, Lock, Trophy;

function Update(float DeltaTime, Rx_HUD HUD)
{
	Super.Update(DeltaTime,HUD);
	if(!bActive)
	{
		Game = Rx_Game(PC.WorldInfo.Game);
		if(Game==None)
			return;
		bActive = true;
		Game.NotifyPingFinished = OnPing;
		Game.NotifyServerListUpdate = OnServers;
		Connection = new class'Rx_HUD_CanvasConnection';
		Refresh();
	}
	Connection.Update(DeltaTime,HUD);
	if(bHosting)
		HostMenu.Update(DeltaTime,HUD);
	if(KnownCount != Game.ListServers.Length)
		Rebuild();
	if(bPending && PC.WorldInfo.RealTimeSeconds-QueryTime>15)
	{
		CancelRefresh();
		bFailed = true;
	}
	if(Game.IsTimerActive('PollServerPings') && PC.WorldInfo.RealTimeSeconds-QueryTime>25)
		Game.ClearTimer('PollServerPings');
}

function CancelRefresh()
{
	bPending = false;
	if(Game==None)
		return;
	if(!bLAN && Game.ServiceBrowser!=None)
	{
		Game.ServiceBrowser.NotifyDelegate = None;
		if(Game.ServiceBrowser.bIsBusy)
			Game.ServiceBrowser.CancelQuery();
	}
	Game.ClearTimer('PollServerPings');
}

function Leave()
{
	CancelRefresh();
	bActive = false;
	if(Game!=None)
	{
		Game.NotifyPingFinished = None;
		Game.NotifyServerListUpdate = None;
	}
	if(Connection!=None)
		Connection.ClosePrompt();
	if(HostMenu!=None)
		HostMenu.CloseHost();
}

function Refresh()
{
	if(Game==None)
		return;
	CancelRefresh();
	Game.ListServers.Length = 0;
	`RxEngineObject.DllCore.clear_pings();
	QueryTime = PC.WorldInfo.RealTimeSeconds;
	LastClick = "";
	First = 0;
	ServerIndex = 0;
	bFailed = false;
	Rebuild();
	if(bLAN)
	{
		// Rx_Game_MainMenu already listens for periodic announcements.
		bFailed = Game.LANBroadcast==None;
		return;
	}
	if(Game.ServiceBrowser==None || Game.ServiceBrowser.MasterServerURL=="")
	{
		bFailed = true;
		return;
	}
	bPending = true;
	Game.ServiceBrowser.NotifyDelegate = QueryComplete;
	Game.ServiceBrowser.GetFromServer();
}

function QueryComplete()
{
	if(!bActive || bLAN)
		return;
	bFailed = Game.ServiceBrowser.bQueryFailed;
	bPending = false;
	Rebuild();
}

function OnServers()
{
	if(!bActive)
		return;
	QueryTime = PC.WorldInfo.RealTimeSeconds;
	Game.StartPings();
	Rebuild();
}

function OnPing()
{
	if(bActive)
		Rebuild();
}

static function string Endpoint(Rx_Game.ServerInfo S)
{
	return S.ServerIP$(S.ServerPort!="" ? ":"$S.ServerPort : "");
}

static function string GameMode(Rx_Game.ServerInfo S)
{
	local int I;
	local string Prefix;
	Prefix = Left(S.MapName,Max(0,InStr(S.MapName,"-")));
	for(I=0; I<class'Rx_GFxFrontEnd_Skirmish'.default.GameModes.Length; ++I)
		if(class'Rx_GFxFrontEnd_Skirmish'.default.GameModes[I].Prefix ~= Prefix)
			return class'Rx_GFxFrontEnd_Skirmish'.default.GameModes[I].GameModeName;
	return S.GameType==1 ? "Command & Conquer" : (S.GameType==2 ? "Tiberian Sun" : "Custom");
}

function Rx_UIDataProvider_MapInfo MapInfo(string PackageName)
{
	local Rx_UIDataProvider_MapInfo Item;
	foreach Game.MapDataProviderList(Item)
		if(Item!=None && Item.MapName ~= PackageName)
			return Item;
	return None;
}

function int FindPicture(string PackageName)
{
	local int I;
	local MapEntry Entry;
	local Rx_UIDataProvider_MapInfo Item;
	I = MapImages.Find('PackageName',PackageName);
	if(I>=0)
		return I;
	Item = MapInfo(PackageName);
	Entry.PackageName = PackageName;
	Entry.Title = Item==None ? Repl(Mid(PackageName,InStr(PackageName,"-")+1),"_"," ") :
		class'Rx_HUD_CanvasSkirmish'.static.MapTitle(Item);
	Entry.Art = class'Rx_HUD_CanvasSkirmish'.static.MapPicture(Item);
	return MapImages.AddItem(Entry);
}

// A region is not part of ServerInfo. Only match explicit server labels.
function bool InRegion(string Title)
{
	Title = Caps(Title);
	switch(RegionFilter)
	{
		case 1: return InStr(Title,"NORTH AMERICA")>=0 || InStr(Title,"[NA]")>=0 || InStr(Title,"US EAST")>=0 || InStr(Title,"US WEST")>=0;
		case 2: return InStr(Title,"SOUTH AMERICA")>=0 || InStr(Title,"[SA]")>=0;
		case 3: return InStr(Title,"EUROPE")>=0 || InStr(Title,"[EU]")>=0 || InStr(Title," UK")>=0;
		case 4: return InStr(Title,"ASIA")>=0 || InStr(Title,"[AS]")>=0;
		case 5: return InStr(Title,"AFRICA")>=0 || InStr(Title,"[AF]")>=0;
		case 6: return InStr(Title,"OCEANIA")>=0 || InStr(Title,"AUSTRALIA")>=0 || InStr(Title,"[AU]")>=0;
	}
	return true;
}

function bool Accepts(Rx_Game.ServerInfo S, string Mode)
{
	if(bFavouritesOnly && Favourites.Find(Endpoint(S))<0)
		return false;
	if(MapFilter!="" && S.MapName!=MapFilter)
		return false;
	if(ModeFilter!="" && ModeFilter!=Mode)
		return false;
	if(bInstalled && MapInfo(S.MapName)==None)
		return false;
	if(PasswordFilter>0 && S.bPassword!=(PasswordFilter==1))
		return false;
	if(RankedFilter>0 && S.Ranked!=(RankedFilter==1))
		return false;
	if(S.MaxPlayers-S.NumPlayers<SlotsFilter && SlotsFilter>0)
		return false;
	if((CapacityFilter==1 && S.MaxPlayers>16) || (CapacityFilter==2 && (S.MaxPlayers<=16 || S.MaxPlayers>32))
		|| (CapacityFilter==3 && S.MaxPlayers<=32))
		return false;
	return InRegion(S.NamePrefix@S.ServerName);
}

function int Compare(int A, int B)
{
	local Rx_Game.ServerInfo L, R;
	local int Result;
	local string S, T;
	L = Game.ListServers[A];
	R = Game.ListServers[B];
	switch(SortColumn)
	{
		case 0: S=Caps(L.MapName); T=Caps(R.MapName); break;
		case 1: S=Caps(L.ServerName); T=Caps(R.ServerName); break;
		case 2: Result=L.NumPlayers-R.NumPlayers; break;
		case 3:
			if((L.Ping<0)!=(R.Ping<0))
				return L.Ping<0 ? -1 : 1;
			Result=R.Ping-L.Ping;
			break;
	}
	if(S!=T)
		Result = S<T ? 1 : -1;
	if(Result==0)
		return B-A;
	return bReverse ? -Result : Result;
}

function Rebuild()
{
	local int I;
	local string Mode;
	local Rx_Game.ServerInfo S;
	VisibleServers.Length=0;
	MapChoices.Length=0;
	ModeChoices.Length=0;
	MapChoices.AddItem("");
	ModeChoices.AddItem("");
	if(MapFilter!="")
		MapChoices.AddItem(MapFilter);
	if(ModeFilter!="")
		ModeChoices.AddItem(ModeFilter);
	KnownCount = Game.ListServers.Length;
	for(I=0; I<KnownCount; ++I)
	{
		S = Game.ListServers[I];
		if(S.isLAN!=bLAN)
			continue;
		Mode = GameMode(S);
		if(MapChoices.Find(S.MapName)<0)
			MapChoices.AddItem(S.MapName);
		if(ModeChoices.Find(Mode)<0)
			ModeChoices.AddItem(Mode);
		if(Accepts(S,Mode))
			VisibleServers.AddItem(I);
	}
	VisibleServers.Sort(Compare);
	for(I=0; I<VisibleServers.Length; ++I)
		if(Endpoint(Game.ListServers[VisibleServers[I]])==Address)
		{
			ServerIndex = I;
			break;
		}
	SelectServer(ServerIndex);
}

function SelectServer(int I)
{
	ServerIndex = Clamp(I,0,Max(0,VisibleServers.Length-1));
	First = ScrollTo(First,ServerIndex,VisibleServers.Length,PageRows);
	if(VisibleServers.Length>0)
		Address = Endpoint(Game.ListServers[VisibleServers[ServerIndex]]);
}

function ToggleFavourite(int I)
{
	local int N;
	local string Value;
	if(I<0 || I>=VisibleServers.Length)
		return;
	Value = Endpoint(Game.ListServers[VisibleServers[I]]);
	N = Favourites.Find(Value);
	if(N<0)
		Favourites.AddItem(Value);
	else
		Favourites.Remove(N,1);
	SaveConfig();
	Rebuild();
}

function Join()
{
	local Rx_Game.ServerInfo S;
	if(VisibleServers.Length==0)
		return;
	S = Game.ListServers[VisibleServers[ServerIndex]];
	Connection.Open(Endpoint(S),S.bPassword);
	if(!S.bPassword)
		Connection.Connect();
}

function string Status()
{
	if(bFailed && VisibleServers.Length==0)
		return bLAN ? "LAN listener unavailable" : "Server list unavailable. Retry or use Enter IP.";
	if(bPending)
		return "Retrieving servers...";
	if(VisibleServers.Length>0)
		return VisibleServers.Length$(VisibleServers.Length==1 ? " server" : " servers")$"    /    Double-click to join. F marks a favourite.";
	if(MapChoices.Length>1 || ModeFilter!="" || bFavouritesOnly)
		return "No matching servers. Check the filters.";
	return bLAN ? "Listening for local servers..." : "No compatible servers found.";
}

function bool IsModal()
{
	return Connection!=None && (Connection.bEnabled || PopupID>=0 || bHosting);
}

function Render()
{
	local int I;
	BeginView();
	if(bHosting)
	{
		HostMenu.Render();
		return;
	}
	Button('Mode',0,"ONLINE",169,161,130,34,!bLAN && !bFilters);
	Button('Mode',1,"LOCAL",300,161,130,34,bLAN && !bFilters);
	Button('Filters',0,"FILTERS",431,161,143,34,bFilters);
	Button('Host',0,"HOST",575,161,117,34);
	Button('Back',0,"BACK",1072,161,125,34);
	Panel(161,200,1044,455);
	if(bFilters)
	{
		DrawFilters();
		return;
	}
	Label("SERVER LIST",184,222,518,24,Ink);
	Header(0,"MAP",184,87);
	Header(1,"SERVER NAME",272,358);
	Header(2,"PLAYERS",631,94);
	Header(3,"PING",726,64);
	First = Clamp(First,0,Max(0,VisibleServers.Length-PageRows));
	for(I=0; I<PageRows && First+I<VisibleServers.Length; ++I)
		DrawServer(First+I,300+I*45);
	if(VisibleServers.Length>0)
	{
		DrawDetails(Game.ListServers[VisibleServers[ServerIndex]]);
		SetupFooter(Status(),false,590);
	}
	else
	{
		Label(Status(),197,407,972,25,Dim,1);
		SetupFooter("F5 to refresh. I to enter an address.",false,590);
	}
	if(VisibleServers.Length>PageRows)
	{
		ScrollBar(801,300,268,VisibleServers.Length,PageRows,First);
		Region('ServerScroll',0,795,298,22,275);
	}
	Button('Join',0,"JOIN",797,614,120,34,false,VisibleServers.Length==0);
	Button('Direct',0,"ENTER IP",933,614,120,34);
	Button('Refresh',0,bPending ? "CANCEL" : "REFRESH",1069,614,122,34);
	if(Connection.bEnabled)
		Connection.Render();
}

function Header(int Column, string Title, float X, float W)
{
	if(SortColumn==Column)
		Title $= bReverse ? "  -" : "  +";
	Button('Sort',Column,Title,X,262,W,30,SortColumn==Column,false,true);
}

function DrawServer(int I, float Y)
{
	local Rx_Game.ServerInfo S;
	local int N;
	local bool bStar;
	local Color C;
	local string Title;

	S = Game.ListServers[VisibleServers[I]];
	N = FindPicture(S.MapName);
	bStar = Favourites.Find(Endpoint(S))>=0;
	if(Region('Server',I,184,Y,606,43) || I==ServerIndex)
		Rect(184,Y,606,43,Highlight);
	else if((I&1)==1)
		Rect(184,Y,606,43,MakeColor(105,160,193,23));
	if(I==ServerIndex)
		Rect(184,Y,2,43,SelectedInk);
	C = I==ServerIndex ? Bright : Ink;
	Picture(MapImages[N].Art,187,Y+2,80,39);
	Rect(187,Y+24,80,17,Backdrop);
	Label(MapImages[N].Title,189,Y+23,76,17,Bright,1);
	Title = S.NamePrefix=="" ? S.ServerName : S.NamePrefix@S.ServerName;
	Label(Title,277,Y+1,331,21,C);
	Label(GameMode(S)$"  ("$S.GameVersion$")",277,Y+23,275,17,Dim);
	if(S.Ranked)
		Picture(Trophy,559,Y+23,17,17,true);
	if(S.bPassword)
		Picture(Lock,605,Y+22,16,17,true);
	Picture(Star,580,Y+22,18,18,true,bStar ? 1.0 : 0.25);
	if(Region('Star',I,578,Y+20,24,23))
		Rect(577,Y+40,23,2,Ink);
	Label(S.NumPlayers$" / "$S.MaxPlayers,636,Y+11,84,20,C,1);
	Label(S.Ping<0 ? "-" : string(S.Ping),728,Y+11,60,20,C,1);
}

function string YesNo(bool Value)
{
	return Value ? "Yes" : "No";
}

function DrawDetails(Rx_Game.ServerInfo S)
{
	local int N;
	N = FindPicture(S.MapName);
	Label(S.ServerName,837,222,343,24,Ink,1);
	Rect(818,224,1,358,Border);
	Picture(MapImages[N].Art,854,256,307,152);
	Label(MapImages[N].Title,837,421,212,20,Ink);
	Label(S.NumPlayers$" / "$S.MaxPlayers$" players",1051,421,128,20,Ink,2);
	Label("Time    "$S.TimeLimit$" min",837,448,165,20,Ink);
	Label("Mines    "$S.MineLimit,1012,448,171,20,Ink);
	Label("Vehicles    "$S.VehicleLimit,837,475,165,20,Ink);
	Label("Crates    "$YesNo(S.CratesEnabled),1012,475,171,20,Ink);
	Label("Password    "$YesNo(S.bPassword),837,502,165,20,Ink);
	Label("Ranked    "$YesNo(S.Ranked),1012,502,171,20,Ink);
	Label("Team shuffle    "$YesNo(S.TeamMode==3 || S.TeamMode==6),837,529,165,20,Ink);
	Label("Steam    "$(S.SteamRequired ? "Required" : "Optional"),1012,529,171,20,Ink);
	Label(Endpoint(S),838,558,346,20,Dim);
}

function string Describe(int ID, int Value)
{
	if(Value==0)
		return "Any";
	switch(ID)
	{
		case 0: return ModeChoices[Value];
		case 1: return MapChoices[Value];
		case 2: return Value==1 ? "Up to 16" : (Value==2 ? "17 to 32" : "Over 32");
		case 3: return "At least "$Value;
		case 4: case 5: return YesNo(Value==1);
		case 6:
			switch(Value)
			{
				case 1: return "North America";
				case 2: return "South America";
				case 3: return "Europe";
				case 4: return "Asia";
				case 5: return "Africa";
				case 6: return "Oceania";
			}
	}
	return "";
}

function Change(int ID, int Value)
{
	switch(ID)
	{
		case 0: ModeFilter=ModeChoices[Value]; break;
		case 1: MapFilter=MapChoices[Value]; break;
		case 2: CapacityFilter=Value; break;
		case 3: SlotsFilter=Value; break;
		case 4: PasswordFilter=Value; break;
		case 5: RankedFilter=Value; break;
		case 6: RegionFilter=Value; break;
		case 7: bInstalled=Value!=0; break;
		case 8: bFavouritesOnly=Value!=0; break;
	}
	Rebuild();
}

function DrawFilters()
{
	Label("FILTER SERVERS",201,227,676,24,Ink);
	Field(0,"Game mode",Max(0,ModeChoices.Find(ModeFilter)),0,ModeChoices.Length-1,CFK_List,201,283,456,36,0.40);
	Field(1,"Map",Max(0,MapChoices.Find(MapFilter)),0,MapChoices.Length-1,CFK_List,201,331,456,36,0.40);
	Field(2,"Capacity",CapacityFilter,0,3,CFK_List,201,379,456,36,0.40);
	Field(3,"Free slots",SlotsFilter,0,16,CFK_List,201,427,456,36,0.40);
	Field(4,"Password",PasswordFilter,0,2,CFK_List,201,475,456,36,0.40);
	Field(5,"Ranked",RankedFilter,0,2,CFK_List,709,283,456,36,0.43);
	Field(6,"Region label",RegionFilter,0,6,CFK_List,709,331,456,36,0.43);
	Field(7,"Registered maps only",int(bInstalled),0,1,CFK_Check,709,379,456,36,0.84);
	Field(8,"Favourites only",int(bFavouritesOnly),0,1,CFK_Check,709,427,456,36,0.84);
	Paragraph("Regions match labels in server names. Unlabelled servers appear under Any.",714,480,440,75,20,Dim);
	SetupFooter(VisibleServers.Length$" matching servers");
	Button('Reset',0,"RESET",903,614,136,34);
	Button('Filters',0,"DONE",1055,614,136,34);
	RenderPopup();
}

function ResetFilters()
{
	ModeFilter = "";
	MapFilter = "";
	CapacityFilter = 0;
	SlotsFilter = 0;
	PasswordFilter = 0;
	RankedFilter = 0;
	RegionFilter = 0;
	bInstalled = false;
	bFavouritesOnly = false;
	Rebuild();
}

function SelectMode(bool bLocal)
{
	bFilters = false;
	if(bLAN!=bLocal)
	{
		CancelRefresh();
		bLAN = bLocal;
		Address = "";
		ResetFilters();
		Refresh();
	}
}

function ToggleHost()
{
	if(bHosting)
	{
		HostMenu.CloseHost();
		bHosting = false;
	}
	else
	{
		if(HostMenu==None)
			HostMenu = new class'Rx_HUD_CanvasHost';
		bFilters = false;
		bHosting = true;
	}
}

function HandleChar(string Ch)
{
	if(Connection!=None && Connection.bEnabled)
		Connection.HandleChar(Ch);
	else if(bHosting)
		HostMenu.HandleChar(Ch);
}

function bool HandleKey(name Key)
{
	if(Connection==None)
		return true;
	if(Connection.bEnabled)
	{
		Connection.HandleKey(Key);
		return true;
	}
	if(bHosting)
	{
		if(!HostMenu.HandleKey(Key))
			ToggleHost();
		return true;
	}
	if(bFilters)
	{
		if(!FieldKey(Key) && (Key=='Escape' || Key=='Tab' || Key=='F' || Key=='XboxTypeS_Y'))
			bFilters=false;
		return true;
	}
	switch(Key)
	{
		case 'Escape': return false;
		case 'Tab': case 'Left': case 'Right': SelectMode(!bLAN); break;
		case 'Up': case 'MouseScrollUp': SelectServer(ServerIndex-1); break;
		case 'Down': case 'MouseScrollDown': SelectServer(ServerIndex+1); break;
		case 'PageUp': SelectServer(ServerIndex-PageRows); break;
		case 'PageDown': SelectServer(ServerIndex+PageRows); break;
		case 'Home': SelectServer(0); break;
		case 'End': SelectServer(VisibleServers.Length-1); break;
		case 'Enter': Join(); break;
		case 'XboxTypeS_X': case 'F': ToggleFavourite(ServerIndex); break;
		case 'F5': Refresh(); break;
		case 'I': Connection.Open("",false); break;
		case 'XboxTypeS_Start': case 'H': ToggleHost(); break;
		case 'XboxTypeS_Y': case 'SpaceBar': bFilters=true; break;
	}
	return true;
}

function bool Click(int MX, int MY)
{
	local name Action;
	local int I;
	if(Connection==None)
		return true;
	if(Connection.bEnabled)
	{
		Connection.Click(MX,MY);
		return true;
	}
	if(bHosting)
	{
		if(!HostMenu.Click(MX,MY))
			ToggleHost();
		return true;
	}
	Pick(MX,MY,Action,I);
	if(bFilters && FieldClick(Action,I))
		return true;
	switch(Action)
	{
		case 'Back': return false;
		case 'Mode': SelectMode(I==1); break;
		case 'Filters': bFilters=!bFilters; break;
		case 'Reset': ResetFilters(); break;
		case 'Host': ToggleHost(); break;
		case 'Star': ToggleFavourite(I); break;
		case 'Direct': Connection.Open("",false); break;
		case 'Refresh':
			if(bPending)
				CancelRefresh();
			else
				Refresh();
			break;
		case 'Join': Join(); break;
		case 'Sort':
			bReverse = I==SortColumn && !bReverse;
			SortColumn = I;
			Rebuild();
			break;
		case 'ServerScroll':
			First = ScrollPosition(Action,VisibleServers.Length,PageRows);
			break;
		case 'Server':
			SelectServer(I);
			if(Address==LastClick && PC.WorldInfo.RealTimeSeconds-LastClickTime<0.45)
				Join();
			LastClick = Address;
			LastClickTime = PC.WorldInfo.RealTimeSeconds;
			break;
	}
	return true;
}

defaultproperties
{
	SortColumn=2
	Trophy=Texture2D'RenXResources.trophy_up'
	Lock=Texture2D'RenXPauseMenu.RenXPauseMenu_I40'
	Star=Texture2D'RenXPauseMenu.RenXPauseMenu_I3A'
}
