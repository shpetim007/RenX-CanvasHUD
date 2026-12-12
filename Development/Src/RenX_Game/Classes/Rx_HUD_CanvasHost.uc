/** Listen-server setup. Dedicated hosting and advertising are server settings. */
class Rx_HUD_CanvasHost extends Rx_HUD_CanvasForm;

var array<Rx_UIDataProvider_MapInfo> Maps;
var int MapIndex, PlayerLimit, Minutes, Credits, Caret, TeamPreference;
var string Password, Problem;
var Texture2D Preview;
var bool bReady, bEditing, bConfirming, bConfirm, bBalanceJoins;

function Update(float DeltaTime, Rx_HUD HUD)
{
	local Rx_UIDataProvider_MapInfo Item;
	Super.Update(DeltaTime,HUD);
	if(bReady || PC==None)
		return;
	foreach Rx_Game(PC.WorldInfo.Game).MapDataProviderList(Item)
		if(Item!=None && Item.MapName!="")
			Maps.AddItem(Item);
	bBalanceJoins = class'Rx_Game'.default.bPlayersBalanceTeams;
	bReady = true;
	if(Maps.Length>0)
		Change(0,0);
}

function CloseHost()
{
	Dismiss();
	bEditing = false;
	bConfirming = false;
	Password = "";
	Problem = "";
	Caret = 0;
}

function string Describe(int ID, int Value)
{
	if(ID==0)
		return class'Rx_HUD_CanvasSkirmish'.static.MapTitle(Maps[Value]);
	if(ID==2)
		return (Value*5)$" min";
	if(ID==3)
		return "$"$(Value*50);
	if(ID==4)
		return Value==0 ? "Automatic" : (Value==1 ? "GDI" : "Nod");
	return string(Value);
}

function Change(int ID, int Value)
{
	switch(ID)
	{
		case 0:
			MapIndex = Value;
			Preview = class'Rx_HUD_CanvasSkirmish'.static.MapPicture(Maps[MapIndex]);
			break;
		case 1: PlayerLimit = Value; break;
		case 2: Minutes = Value*5; break;
		case 3: Credits = Value*50; break;
		case 4: TeamPreference = Value; break;
		case 5: bBalanceJoins = Value!=0; break;
	}
}

function Render()
{
	local string Hint;
	BeginView();
	Panel(199,185,1044,470);
	Label("HOST A LISTEN SERVER",236,208,892,37,Ink);
	if(Maps.Length==0)
		Label("No registered maps found.",235,315,786,30,Ink);
	else
	{
		Field(0,"Map",MapIndex,0,Maps.Length-1,CFK_List,232,272,516,41,0.36);
		Field(1,"Max players",PlayerLimit,2,64,CFK_Range,232,326,516,41,0.36);
		Field(2,"Time limit",Minutes/5,1,24,CFK_Range,232,380,516,41,0.36);
		Field(3,"Starting credits",Credits/50,0,200,CFK_Range,232,434,516,41,0.36);
		Label("Password",237,498,162,28,Ink);
		Rect(418,492,330,38,bEditing ? Highlight : Backdrop);
		Region('Password',0,418,492,330,38);
		Label((Password=="" && !bEditing) ? "Optional" : EditLine(Password,bEditing ? Caret : -1,24,true),
			429,497,306,27,Ink);
		Field(4,"Preferred team",TeamPreference,0,2,CFK_List,232,541,516,41,0.36);
		Field(5,"Balance teams on join",int(bBalanceJoins),0,1,CFK_Check,791,541,402,41,0.85);
		Picture(Preview,791,272,402,201);
		Label(PC.WorldInfo.GRI.ServerName,791,489,402,28,Ink,1);
		Label("Name and port use the server configuration.",791,518,402,20,Dim,1);
		Drag();
	}
	Hint = Problem=="" ? "Tab edits the password. F10 starts the match." : Problem;
	Label(Hint,233,602,684,25,Ink);
	Button('Back',0,"BACK",954,611,135,40);
	Button('Start',0,"START",1091,611,135,40,false,Maps.Length==0);
	RenderPopup();
	if(bConfirming)
		Dialog("HOST MATCH","Start a network game on this PC? Other players can connect to it.", "START","CANCEL",bConfirm);
}

function RequestLaunch()
{
	if(Maps.Length==0)
		return;
	if(!class'Rx_HUD_CanvasConnection'.static.ValidPassword(Password))
	{
		Problem = "Use a password without spaces or URL separators.";
		return;
	}
	bEditing = false;
	bConfirming = true;
	bConfirm = false;
}

function Launch()
{
	local string URL;
	URL = Maps[MapIndex].MapName$"?Listen?bIsLanMatch=true?MaxPlayers="$PlayerLimit$
		"?TimeLimit="$Minutes$"?StartingCredits="$Credits$"?BalanceTeams="$string(bBalanceJoins)$
		"?Team="$(TeamPreference==0 ? 255 : TeamPreference-1);
	if(Password!="")
		URL $= "?GamePassword="$Password;
	CloseHost();
	if(Rx_Game(PC.WorldInfo.Game).LANBroadcast!=None)
		Rx_Game(PC.WorldInfo.Game).LANBroadcast.Close();
	PC.ClientTravel(URL,TRAVEL_Absolute);
}

function HandleChar(string Ch)
{
	if(bEditing)
		InsertChar(Ch,Password,Caret,64);
}

function bool HandleKey(name Key)
{
	if(Key=='XboxTypeS_Y')
		Key = 'Tab';
	if(bConfirming)
	{
		if(Key=='Enter' && bConfirm)
			Launch();
		else if(Key=='Escape' || Key=='Enter')
			bConfirming=false;
		else if(Key=='Tab' || Key=='Left' || Key=='Right')
			bConfirm=!bConfirm;
		return true;
	}
	if(PopupID>=0)
		return FieldKey(Key);
	if(bEditing)
	{
		if(Key=='Enter' || Key=='Escape' || Key=='Tab')
			bEditing = false;
		else
			EditKey(Key,Password,Caret);
		return true;
	}
	if(Key=='Escape')
		return false;
	if(Key=='Tab')
		bEditing = true;
	else if(Key=='F10' || Key=='XboxTypeS_Start')
		RequestLaunch();
	else
		FieldKey(Key);
	return true;
}

function bool Click(int MX, int MY)
{
	local name Action;
	local int Index;
	Pick(MX,MY,Action,Index);
	if(bConfirming)
	{
		if(Action=='Accept')
			Launch();
		else if(Action=='Cancel')
			bConfirming=false;
		return true;
	}
	bEditing = Action=='Password';
	if(FieldClick(Action,Index))
		return true;
	if(Action=='Start')
		RequestLaunch();
	return Action!='Back';
}

defaultproperties
{
	PlayerLimit=16
	Minutes=35
	Credits=150
}
