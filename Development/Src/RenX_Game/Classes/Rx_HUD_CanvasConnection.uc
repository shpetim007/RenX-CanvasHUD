/** Join prompt. Keep the password out of saved addresses, search history and UI logs. */
class Rx_HUD_CanvasConnection extends Rx_HUD_CanvasView;

var string Address, Password, Problem;
var int FocusIndex, Caret[2];
var bool bLocked, bSpectate;

function Open(string Endpoint, bool bServer)
{
	bEnabled = true;
	Address = Endpoint;
	Password = "";
	bLocked = bServer;
	bSpectate = false;
	FocusIndex = int(bLocked);
	Caret[0] = Len(Address);
	Caret[1] = 0;
	Problem = "";
	Controls.Length = 0;
}

static function bool Digits(string S)
{
	local int I;
	for(I=0; I<Len(S); ++I)
		if(InStr("0123456789",Mid(S,I,1))<0)
			return false;
	return Len(S)>0;
}

// Validate a UE3 IPv4 address or DNS name with an optional decimal port.
static function bool ValidAddress(string Endpoint)
{
	local int I, N;
	local string Host, Port, Part;
	local bool bNumeric;
	local array<string> Parts;

	N = InStr(Endpoint,":");
	if(N>=0)
	{
		Port = Mid(Endpoint,N+1);
		if(Len(Port)>5 || !Digits(Port) || int(Port)<1 || int(Port)>65535)
			return false;
	}
	Host = N<0 ? Endpoint : Left(Endpoint,N);
	if(Host ~= "localhost")
		return true;
	if(Len(Host)>253 || InStr(Host,".")<1 || Right(Host,1)=="." || InStr(Host,"..")>=0)
		return false;
	bNumeric = true;
	for(I=0; I<Len(Host); ++I)
	{
		Part = Caps(Mid(Host,I,1));
		if(InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-.",Part)<0)
			return false;
		if(InStr("0123456789.",Part)<0)
			bNumeric = false;
	}
	ParseStringIntoArray(Host,Parts,".",false);
	if(bNumeric && Parts.Length!=4)
		return false;
	foreach Parts(Part)
	{
		if(Len(Part)==0 || Len(Part)>63 || Left(Part,1)=="-" || Right(Part,1)=="-")
			return false;
		if(bNumeric && (Len(Part)>3 || int(Part)>255))
			return false;
	}
	return true;
}

static function bool ValidPassword(string Value)
{
	local int I;
	for(I=0; I<Len(Value); ++I)
		if(!IsPrintable(Mid(Value,I,1)) || InStr("?#| "$Chr(34),Mid(Value,I,1))>=0)
			return false;
	return true;
}

function ClosePrompt()
{
	Password = "";
	Problem = "";
	bEnabled = false;
}

function Connect()
{
	local string URL;
	if(!ValidAddress(Address))
	{
		Problem = "Use a host or IPv4 address and optional port from 1 to 65535.";
		bLocked = false;
		FocusIndex = 0;
		return;
	}
	if((bLocked && Password=="") || !ValidPassword(Password))
	{
		Problem = "Enter a password without spaces or URL separators.";
		FocusIndex = 1;
		return;
	}
	URL = Address;
	if(URL ~= "localhost" || Left(URL,10) ~= "localhost:")
		URL = "127.0.0.1"$Mid(Address,9);
	if(Password!="")
		URL $= "?Password="$Password;
	if(bSpectate)
		URL $= "?SpectatorOnly=1";
	ClosePrompt();
	if(Rx_Game(PC.WorldInfo.Game).LANBroadcast!=None)
		Rx_Game(PC.WorldInfo.Game).LANBroadcast.Close();
	PC.ClientTravel(URL,TRAVEL_Absolute);
}

function Render()
{
	BeginView();
	Cover(MakeColor(0,6,13,175));
	Panel(356,199,654,366);
	Label(bLocked ? "PASSWORD REQUIRED" : "DIRECT CONNECT",381,218,604,33,Ink,1);
	Label("SERVER ADDRESS",384,269,194,28,Ink);
	Label("PASSWORD",384,323,194,28,Ink);
	Rect(579,265,400,39,FocusIndex==0 ? Highlight : Backdrop);
	Rect(579,319,400,39,FocusIndex==1 ? Highlight : Backdrop);
	if(!bLocked)
		Region('Edit',0,579,265,400,39);
	Region('Edit',1,579,319,400,39);
	Label(EditLine(Address,FocusIndex==0 ? Caret[0] : -1,33),589,270,379,27,Bright);
	Label(EditLine(Password,FocusIndex==1 ? Caret[1] : -1,33,true),589,324,379,27,Bright);
	Button('Spectate',2,bSpectate ? "SPECTATE" : "JOIN AS PLAYER",579,372,400,36,FocusIndex==2,false,true);
	Label(Problem=="" ? "Example   127.0.0.1:7777" : Problem,384,429,592,24,Problem=="" ? Dim : SelectedInk,1);
	Button('Connect',3,"CONNECT",472,489,207,41,FocusIndex==3);
	Button('Close',4,"CANCEL",688,489,207,41,FocusIndex==4);
}

function HandleChar(string Ch)
{
	if(FocusIndex==0 && !bLocked)
		InsertChar(Ch,Address,Caret[0],259);
	else if(FocusIndex==1)
		InsertChar(Ch,Password,Caret[1],64);
}

function HandleKey(name Key)
{
	if(Key=='Escape')
		ClosePrompt();
	else if(Key=='Tab' || Key=='Down' || Key=='Up')
	{
		do
		{
			FocusIndex = (FocusIndex+(Key=='Up' ? 4 : 1))%5;
		}
		until(!bLocked || FocusIndex!=0);
	}
	else if(Key=='Enter' || (Key=='SpaceBar' && FocusIndex>=2))
	{
		if(FocusIndex==4)
			ClosePrompt();
		else if(FocusIndex==2)
			bSpectate = !bSpectate;
		else
			Connect();
	}
	else if(FocusIndex==0 && !bLocked)
		EditKey(Key,Address,Caret[0]);
	else if(FocusIndex==1)
		EditKey(Key,Password,Caret[1]);
}

function Click(int MX, int MY)
{
	local name Action;
	local int Index;
	if(!Pick(MX,MY,Action,Index))
		return;
	FocusIndex = Index;
	if(Action!='Edit')
		HandleKey('Enter');
}

defaultproperties
{
	bEnabled=false
}
