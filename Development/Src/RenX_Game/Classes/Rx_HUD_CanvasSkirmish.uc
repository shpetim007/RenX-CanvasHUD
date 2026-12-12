/** Offline games use the same map providers, presets and URL keys as the SDK. */
class Rx_HUD_CanvasSkirmish extends Rx_HUD_CanvasForm config(Menu);

// SavePerObjectConfig() on the SDK's map provider is a stub. Keep user changes
// in UDKMenu.ini by package name, without writing to shipped map metadata.
struct SkirmishRules
{
	var string PackageName;
	var int GDIDifficulty, NodDifficulty, GDITactic, NodTactic;
	var int GDIAttack, NodAttack, GDICount, NodCount;
	var int Team, Credits, TimeIndex, MineIndex, VehicleIndex;
	var bool bFriendlyFire, bRepair, bDestruction, bPedestal, bExpiry;
};

var config array<SkirmishRules> Saved;
var config string LastMap;
var SkirmishRules Rules;
var Rx_Game Game;
var array<int> Modes;
var array<Rx_UIDataProvider_MapInfo> Maps;
var int Mode, SelectedMap, First, Tab;
var Texture2D Preview;
var bool bReady, bChanged;
var string Notice;

const MapRows = 11;

function Update(float DeltaTime, Rx_HUD HUD)
{
	local int I, J;
	local string Prefix;
	local Rx_UIDataProvider_MapInfo Item;

	Super.Update(DeltaTime,HUD);
	if(bReady)
		return;
	Game = Rx_Game(HUD.WorldInfo.Game);
	if(Game==None)
		return;
	for(I=0; I<class'Rx_GFxFrontEnd_Skirmish'.default.GameModes.Length; ++I)
	{
		Prefix = class'Rx_GFxFrontEnd_Skirmish'.default.GameModes[I].Prefix;
		foreach Game.MapDataProviderList(Item)
		{
			if(Item==None || !(Left(Item.MapName,Len(Prefix)+1) ~= (Prefix$"-")))
				continue;
			J = Modes.Find(I);
			if(J<0)
				J = Modes.AddItem(I);
			if(Item.MapName ~= LastMap)
				Mode = J;
		}
	}
	bReady = true;
	if(Modes.Length==0)
		Notice = "No maps registered. Install a map and its matching map info INI in UDKGame/Config.";
	else if(class'Rx_GFxFrontEnd_Skirmish'.default.TimeLimitPresets.Length==0 ||
		class'Rx_GFxFrontEnd_Skirmish'.default.MineLimitPresets.Length==0 ||
		class'Rx_GFxFrontEnd_Skirmish'.default.Difficulties.Length==0 ||
		class'Rx_GFxFrontEnd_Skirmish'.default.TacticStyles.Length==0)
		Notice = "Skirmish presets are missing from the Menu configuration.";
	else
		SetMode(Mode);
}

function SetMode(int Index)
{
	local Rx_UIDataProvider_MapInfo Item;
	local int N;
	local string Prefix;

	SaveSelection();
	Mode = Clamp(Index,0,Modes.Length-1);
	Prefix = class'Rx_GFxFrontEnd_Skirmish'.default.GameModes[Modes[Mode]].Prefix;
	Maps.Length = 0;
	foreach Game.MapDataProviderList(Item)
	{
		if(Item!=None && Left(Item.MapName,Len(Prefix)+1) ~= (Prefix$"-"))
		{
			if(Item.MapName ~= LastMap)
				N = Maps.Length;
			Maps.AddItem(Item);
		}
	}
	First = 0;
	SelectMap(N);
}

static function string MapTitle(Rx_UIDataProvider_MapInfo Item)
{
	if(Item.FriendlyName!="" && Item.FriendlyName!="<Strings:UTGameUI.Generic.NoName>")
		return Item.FriendlyName;
	return Repl(Mid(Item.MapName,InStr(Item.MapName,"-")+1),"_"," ");
}

static function Texture2D MapPicture(Rx_UIDataProvider_MapInfo Item)
{
	local Texture2D Art;
	if(Item!=None && Item.PreviewImageMarkup!="")
		Art = Texture2D(DynamicLoadObject(Item.PreviewImageMarkup,class'Texture2D',true));
	if(Art==None)
		Art = Texture2D(DynamicLoadObject("RenXFrontEnd.MapImage.___map-pic-missing-cameo",class'Texture2D',true));
	return Art;
}

function SelectMap(int N)
{
	local int Index;
	local Rx_UIDataProvider_MapInfo Item;
	if(Maps.Length==0)
		return;
	SaveSelection();
	SelectedMap = Clamp(N,0,Maps.Length-1);
	First = ScrollTo(First,SelectedMap,Maps.Length,MapRows);
	Item = Maps[SelectedMap];
	Preview = MapPicture(Item);
	Index = Saved.Find('PackageName',Item.MapName);
	if(Index>=0)
		Rules = Saved[Index];
	else
	{
		Rules.PackageName = Item.MapName;
		Rules.GDIDifficulty = Item.LastGDIBotItemPosition;
		Rules.NodDifficulty = Item.LastNodBotItemPosition;
		Rules.GDITactic = Item.LastGDITacticStyleItemPosition;
		Rules.NodTactic = Item.LastNodTacticStyleItemPosition;
		Rules.GDIAttack = Item.GDIAttackingValue;
		Rules.NodAttack = Item.NodAttackingValue;
		Rules.GDICount = Item.GDIBotValue;
		Rules.NodCount = Item.NodBotValue;
		Rules.Team = Item.LastStartingTeamItemPosition;
		Rules.Credits = Item.StartingCreditsValue;
		Rules.TimeIndex = Item.LastTimeLimitItemPosition;
		Rules.MineIndex = Item.LastMineLimitItemPosition;
		Rules.VehicleIndex = Item.LastVehicleLimitItemPosition;
		Rules.bFriendlyFire = Item.bFriendlyFire;
		Rules.bRepair = Item.bCanRepairBuildings;
		Rules.bDestruction = Item.bBaseDestruction;
		Rules.bPedestal = Item.bEndGamePedistal;
		Rules.bExpiry = Item.bTimeLimitExpiry;
	}
	NormalizeRules();
}

function NormalizeRules()
{
	local int MaxLevel, MaxStyle;
	MaxLevel = class'Rx_GFxFrontEnd_Skirmish'.default.Difficulties.Length-1;
	MaxStyle = class'Rx_GFxFrontEnd_Skirmish'.default.TacticStyles.Length-1;
	Rules.GDIDifficulty = Clamp(Rules.GDIDifficulty,0,MaxLevel);
	Rules.NodDifficulty = Clamp(Rules.NodDifficulty,0,MaxLevel);
	Rules.GDITactic = Clamp(Rules.GDITactic,0,MaxStyle);
	Rules.NodTactic = Clamp(Rules.NodTactic,0,MaxStyle);
	Rules.GDIAttack = Clamp(Rules.GDIAttack,0,100);
	Rules.NodAttack = Clamp(Rules.NodAttack,0,100);
	Rules.Team = Clamp(Rules.Team,0,2);
	Rules.GDICount = Clamp(Rules.GDICount,1,16);
	Rules.NodCount = Clamp(Rules.NodCount,1,16);
	Rules.Credits = Clamp(Rules.Credits,0,10000);
	Rules.TimeIndex = Clamp(Rules.TimeIndex,0,class'Rx_GFxFrontEnd_Skirmish'.default.TimeLimitPresets.Length-1);
	Rules.MineIndex = Clamp(Rules.MineIndex,0,class'Rx_GFxFrontEnd_Skirmish'.default.MineLimitPresets.Length-1);
	Rules.VehicleIndex = Clamp(Rules.VehicleIndex,0,Max(0,class'Rx_GFxFrontEnd_Skirmish'.default.VehicleLimit-7));
}

function SaveSelection()
{
	local int I;
	if(Rules.PackageName=="" || (!bChanged && LastMap==Rules.PackageName))
		return;
	LastMap = Rules.PackageName;
	I = Saved.Find('PackageName',LastMap);
	if(I<0)
		Saved.AddItem(Rules);
	else
		Saved[I] = Rules;
	SaveConfig();
	bChanged = false;
}

function string Describe(int ID, int Value)
{
	switch(ID)
	{
		case 0: return Caps(class'Rx_GFxFrontEnd_Skirmish'.default.GameModes[Modes[Value]].GameModeName);
		case 1: case 5: return class'Rx_GFxFrontEnd_Skirmish'.default.Difficulties[Value].Level;
		case 2: case 6: return class'Rx_GFxFrontEnd_Skirmish'.default.TacticStyles[Value].Description;
		case 3: case 7: return Value$" %";
		case 9: return Value==0 ? "GDI" : (Value==1 ? "Nod" : "Random");
		case 10: return "$"$(Value*50);
		case 11: return class'Rx_GFxFrontEnd_Skirmish'.default.TimeLimitPresets[Value]$" min";
		case 12: return string(class'Rx_GFxFrontEnd_Skirmish'.default.MineLimitPresets[Value]);
		case 13: return string(Value+7);
	}
	return string(Value);
}

function Change(int ID, int Value)
{
	switch(ID)
	{
		case 0: SetMode(Value); return;
		case 1: Rules.GDIDifficulty=Value; break;
		case 2: Rules.GDITactic=Value; break;
		case 3: Rules.GDIAttack=Value; break;
		case 4: Rules.GDICount=Value; break;
		case 5: Rules.NodDifficulty=Value; break;
		case 6: Rules.NodTactic=Value; break;
		case 7: Rules.NodAttack=Value; break;
		case 8: Rules.NodCount=Value; break;
		case 9: Rules.Team=Value; break;
		case 10: Rules.Credits=Value*50; break;
		case 11: Rules.TimeIndex=Value; break;
		case 12: Rules.MineIndex=Value; break;
		case 13: Rules.VehicleIndex=Value; break;
		case 14: Rules.bFriendlyFire=Value!=0; break;
		case 15: Rules.bRepair=Value!=0; break;
		case 16: Rules.bDestruction=Value!=0; break;
		case 17: Rules.bPedestal=Value!=0; break;
		case 18: Rules.bExpiry=Value!=0; break;
	}
	bChanged = true;
}

function Render()
{
	local string Help;
	BeginView();
	Button('Tab',0,"MAP",169,161,130,34,Tab==0);
	Button('Tab',1,"GAME",300,161,130,34,Tab==1,Maps.Length==0);
	Panel(161,200,1044,455);
	if(Maps.Length>0)
	{
		if(Tab==0)
			DrawMaps();
		else
			DrawRules();
		Help = Tab==0 ? "Select a game mode and map. Tab opens match rules." : "Team sizes include you. F10 launches the match.";
		if(Tab==1 && (FocusID==2 || FocusID==6))
			Help = "Tactic is saved with this map. The SDK applies attack strength during play.";
		Drag();
	}
	SetupFooter(Notice!="" ? Notice : Help,Notice!="");
	Button('Back',0,"BACK",903,614,136,34);
	Button('Launch',0,"LAUNCH",1055,614,136,34,false,Maps.Length==0);
	RenderPopup();
}

function DrawMaps()
{
	local int I, N;
	local float Y;
	local Rx_UIDataProvider_MapInfo Item;
	Item = Maps[SelectedMap];
	Field(0,"Game mode",Mode,0,Modes.Length-1,CFK_List,201,237,442,32,0.38);
	First = Clamp(First,0,Max(0,Maps.Length-MapRows));
	for(I=0; I<MapRows && I+First<Maps.Length; ++I)
	{
		N = I+First;
		Y = 289+I*25;
		if(Region('Map',N,201,Y,422,25) || SelectedMap==N)
			Rect(201,Y,422,25,Highlight);
		if(SelectedMap==N)
			Rect(201,Y,2,25,SelectedInk);
		Label(MapTitle(Maps[N]),212,Y+2,402,21,SelectedMap==N ? Bright : Ink);
	}
	if(Maps.Length>MapRows)
	{
		ScrollBar(634,289,275,Maps.Length,MapRows,First);
		Region('ListScroll',0,627,289,22,275);
	}

	Rect(672,237,1,327,Border);
	Picture(Preview,703,237,462,231);
	MapDetail("Size",Fallback(Item.Size),703,485);
	MapDetail("Style",Fallback(Item.Style),703,511);
	MapDetail("Recommended players",Fallback(Item.NumPlayers),703,537);
	MapDetail("Air vehicles",Fallback(Item.AirVehicles),949,485);
	MapDetail("Tech buildings",string(Item.TechBuildings),949,511);
	MapDetail("Base defences",Fallback(Item.BaseDefences),949,537);
}

function MapDetail(string Caption, string Value, float X, float Y)
{
	Label(Caption,X,Y+1,119,18,Dim);
	Label(Value,X+122,Y,94,20,Bright,2);
}

function string Fallback(string Value)
{
	return Value=="" ? "Unspecified" : Value;
}

function DrawRules()
{
	local int I, K;
	local float X;
	for(I=0; I<2; ++I)
	{
		K = 4*I;
		X = 201+508*I;
		Label(I==0 ? "GDI" : "NOD",X,211,456,24,I==0 ? MakeColor(255,207,73,255) : MakeColor(255,80,66,255));
		Field(K+1,"Bot difficulty", I==0 ? Rules.GDIDifficulty : Rules.NodDifficulty,0,
			class'Rx_GFxFrontEnd_Skirmish'.default.Difficulties.Length-1,CFK_List,X,239,456,31);
		Field(K+2,"Tactic", I==0 ? Rules.GDITactic : Rules.NodTactic,0,
			class'Rx_GFxFrontEnd_Skirmish'.default.TacticStyles.Length-1,CFK_List,X,273,456,31);
		Field(K+3,"Attack strength",I==0 ? Rules.GDIAttack : Rules.NodAttack,0,100,CFK_Range,X,307,456,31);
		Field(K+4,"Team size",I==0 ? Rules.GDICount : Rules.NodCount,1,16,CFK_Range,X,341,456,31);
	}
	Rect(201,386,964,1,Border);
	Field(9,"Starting team",Rules.Team,0,2,CFK_List,201,397,456,31);
	Field(10,"Starting credits",Rules.Credits/50,0,200,CFK_Range,201,433,456,31);
	Field(11,"Time limit",Rules.TimeIndex,0,class'Rx_GFxFrontEnd_Skirmish'.default.TimeLimitPresets.Length-1,CFK_List,201,469,456,31);
	Field(12,"Mine limit",Rules.MineIndex,0,class'Rx_GFxFrontEnd_Skirmish'.default.MineLimitPresets.Length-1,CFK_List,201,505,456,31);
	Field(13,"Vehicle limit",Rules.VehicleIndex,0,Max(0,class'Rx_GFxFrontEnd_Skirmish'.default.VehicleLimit-7),CFK_Step,201,541,456,31);
	Field(14,"Friendly fire",int(Rules.bFriendlyFire),0,1,CFK_Check,709,397,456,31,0.86);
	Field(15,"Repair buildings",int(Rules.bRepair),0,1,CFK_Check,709,433,456,31,0.86);
	Field(16,"Base destruction",int(Rules.bDestruction),0,1,CFK_Check,709,469,456,31,0.86);
	Field(17,"End game pedestal",int(Rules.bPedestal),0,1,CFK_Check,709,505,456,31,0.86);
	Field(18,"Time limit expiry",int(Rules.bExpiry),0,1,CFK_Check,709,541,456,31,0.86);
}

function string BuildURL(int Team)
{
	// Preserve the legacy spelling of Strengh and Pedistal. Rx_Game parses those names.
	return Maps[SelectedMap].MapName
		$"?Team="$Team
		$"?Numplay="$(Rules.GDICount+Rules.NodCount)
		$"?GDIBotCount="$(Rules.GDICount-int(Team==0))
		$"?NODBotCount="$(Rules.NodCount-int(Team==1))
		$"?GDIDifficulty="$Rules.GDIDifficulty
		$"?NODDifficulty="$Rules.NodDifficulty
		$"?GDIAttackingStrengh="$Rules.GDIAttack
		$"?NodAttackingStrengh="$Rules.NodAttack
		$"?StartingCredits="$Rules.Credits
		$"?TimeLimit="$class'Rx_GFxFrontEnd_Skirmish'.default.TimeLimitPresets[Rules.TimeIndex]
		$"?MineLimit="$class'Rx_GFxFrontEnd_Skirmish'.default.MineLimitPresets[Rules.MineIndex]
		$"?VehicleLimit="$(Rules.VehicleIndex+7)
		$"?IsFriendlyfire="$Rules.bFriendlyFire
		$"?CanRepairBuildings="$Rules.bRepair
		$"?HasBaseDestruction="$Rules.bDestruction
		$"?HasEndGamePedistal="$Rules.bPedestal
		$"?HasTimeLimitExpiry="$Rules.bExpiry;
}

function Launch()
{
	if(Maps.Length==0 || PC==None)
		return;
	SaveSelection();
	Notice = "Loading "$MapTitle(Maps[SelectedMap])$"...";
	PC.ClientTravel(BuildURL(Rules.Team==2 ? Rand(2) : Rules.Team),TRAVEL_Absolute);
}

function SwitchTab(int N)
{
	if(Maps.Length==0)
		return;
	Tab = N;
	FocusID = Tab;
	Dismiss();
}

function bool HandleKey(name Key)
{
	if(PopupID>=0)
		return FieldKey(Key);
	if(Key=='Escape')
		return false;
	if(Key=='Tab' || Key=='XboxTypeS_Y')
		SwitchTab(1-Tab);
	else if(Key=='F10' || Key=='XboxTypeS_Start')
		Launch();
	else if(Tab==1)
		FieldKey(Key);
	else if(Maps.Length>0)
	{
		switch(Key)
		{
			case 'Up': case 'MouseScrollUp': SelectMap(SelectedMap-1); break;
			case 'Down': case 'MouseScrollDown': SelectMap(SelectedMap+1); break;
			case 'Home': SelectMap(0); break;
			case 'End': SelectMap(Maps.Length-1); break;
			case 'PageUp': SelectMap(SelectedMap-MapRows); break;
			case 'PageDown': SelectMap(SelectedMap+MapRows); break;
			case 'Left': case 'Right': FieldKey(Key); break;
			case 'Enter': SwitchTab(1); break;
		}
	}
	return true;
}

function bool Click(int MX, int MY)
{
	local name Action;
	local int Index;
	Pick(MX,MY,Action,Index);
	if(FieldClick(Action,Index))
		return true;
	switch(Action)
	{
		case 'Tab': SwitchTab(Index); break;
		case 'Map': SelectMap(Index); break;
		case 'ListScroll': First=ScrollPosition(Action,Maps.Length,MapRows); break;
		case 'Back': return false;
		case 'Launch': Launch(); break;
	}
	return true;
}
