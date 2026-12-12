/** One history and editor for the pause and match result screens. */
class Rx_HUD_CanvasChat extends Rx_HUD_CanvasView;

struct HistoryLine
{
	var int EntryIndex;
	var bool bFirst;
	var string Text;
};

var array<HistoryLine> Rows;
var array<Rx_PRI> People;
var int FilterID, PlayerOffset, PlayerRows, ViewRows, ScrollBack, SeenSerial;
var int Channel, Caret, Unread;
var float LastWidth, LastUnit, LastRowH, PeopleLeft;
var bool bEditing, bCompact, bRefresh;
var string Draft, Notice;

function Update(float DeltaTime, Rx_HUD HUD)
{
	local PlayerReplicationInfo PRI;
	Super.Update(DeltaTime, HUD);
	if(PC == None || HUD.WorldInfo.GRI == None)
		return;
	People.Length = 0;
	foreach HUD.WorldInfo.GRI.PRIArray(PRI)
	{
		if(PRI != None && PRI != PC.PlayerReplicationInfo && !PRI.bBot &&
			Rx_PRI(PRI) != None && !Rx_PRI(PRI).bIsScripted)
			People.AddItem(Rx_PRI(PRI));
	}
}

function SetChannel(int NewChannel, optional int Recipient=-1)
{
	Channel = NewChannel;
	FilterID = Recipient;
	ScrollBack = 0;
	Unread = 0;
	Notice = "";
	bRefresh = true;
}

function int PersonIndex()
{
	local int I;
	for(I=0; I<People.Length; ++I)
		if(People[I] != None && People[I].PlayerID == FilterID)
			return I;
	return -1;
}

function Reflow(float W, float RowH)
{
	local Rx_HUD.CanvasChatLogEntry Entry;
	local HistoryLine Row;
	local array<string> Pieces;
	local int I, J, OldCount;

	if(!bRefresh && SeenSerial == RenxHud.CanvasChatSerial && W == LastWidth &&
		LastUnit == Unit && LastRowH == RowH)
		return;
	OldCount = Rows.Length;
	Rows.Length = 0;
	for(I=0; I<RenxHud.CanvasChatHistory.Length; ++I)
	{
		Entry = RenxHud.CanvasChatHistory[I];
		if(Entry.bPrivate != (Channel == 2) ||
			(Entry.bPrivate && Entry.PlayerID != FilterID) ||
			(Channel == 1 && !Entry.bTeam))
			continue;
		Wrap(Entry.Text, W, RowH, Pieces);
		Row.EntryIndex = I;
		for(J=0; J<Pieces.Length; ++J)
		{
			Row.bFirst = J == 0;
			Row.Text = Pieces[J];
			Rows.AddItem(Row);
		}
	}
	if(ScrollBack > 0 && !bRefresh && SeenSerial != RenxHud.CanvasChatSerial)
	{
		ScrollBack += Max(0,Rows.Length-OldCount);
		Unread += Max(0,Rows.Length-OldCount);
	}
	SeenSerial = RenxHud.CanvasChatSerial;
	LastWidth = W;
	LastRowH = RowH;
	LastUnit = Unit;
	bRefresh = false;
}

function Render(float X, float Y, float W, float H, bool bResults)
{
	local Rx_HUD.CanvasChatLogEntry Entry;
	local int I, Start, Item, MaxBack;
	local float BodyX, BodyW, RowH, RowY, TextH, Bottom, NameW;
	local string Caption;
	local Color BodyInk;

	BeginView();
	bCompact = bResults;
	if(PC == None)
		return;
	PeopleLeft = X+W;
	Bottom = Y+H;
	Panel(X,Y,W,H);
	if(!bCompact)
	{
		Button('Channel',0,"ALL",X+14,Y+12,112,32,Channel==0);
		Button('Channel',1,"TEAM",X+126,Y+12,112,32,Channel==1);
		Button('Channel',2,"PRIVATE",X+238,Y+12,125,32,Channel==2);
		PeopleLeft = X+W-235;
		Label("PLAYERS",PeopleLeft+12,Y+13,195,27,Ink,1);
		Rect(PeopleLeft,Y+6,1,H-12,Border);
		PlayerRows = Max(1,int((H-68)/25));
		PlayerOffset = Clamp(PlayerOffset,0,Max(0,People.Length+1-PlayerRows));
		for(I=0; I<PlayerRows && PlayerOffset+I<=People.Length; ++I)
		{
			Item = PlayerOffset+I-1;
			if(Item >= 0 && People[Item] == None)
				continue;
			RowY = Y+52+25*I;
			if(Region('Player',Item,PeopleLeft+6,RowY,206,25) ||
				(Channel == 2 && (Item < 0 ? FilterID == -1 : People[Item].PlayerID == FilterID)))
				Rect(PeopleLeft+6,RowY,206,25,Highlight);
			Label(Item < 0 ? "Host" : People[Item].PlayerName,PeopleLeft+12,RowY,193,22,Ink);
		}
		ScrollBar(PeopleLeft+216,Y+52,H-64,People.Length+1,PlayerRows,PlayerOffset);
		if(People.Length+1>PlayerRows)
			Region('PeopleScroll',0,PeopleLeft+212,Y+52,17,H-64);
		W -= 235;
		Y += 49;
	}
	RowH = bCompact ? 19 : 24;
	TextH = RowH-2;
	NameW = W*0.24;
	BodyX = X+62+NameW;
	BodyW = W-BodyX+X-22;
	ViewRows = Max(1,int((Bottom-Y-49)/RowH));
	Reflow(BodyW,TextH);
	MaxBack = Max(0,Rows.Length-ViewRows);
	ScrollBack = Clamp(ScrollBack,0,MaxBack);
	if(ScrollBack == 0)
		Unread = 0;
	Start = Max(0,MaxBack-ScrollBack);
	for(I=0; I<ViewRows && Start+I<Rows.Length; ++I)
	{
		RowY = Y+5+I*RowH;
		Entry = RenxHud.CanvasChatHistory[Rows[Start+I].EntryIndex];
		if(Rows[Start+I].bFirst)
		{
			Label(Entry.Timestamp,X+8,RowY,45,TextH,Dim);
			Caption = Entry.SpeakerName;
			if(Entry.bPrivate)
				Caption = (Entry.bOutgoing ? "To " : "From ") $ Caption;
			else if(Entry.bTeam)
				Caption = "[T] " $ Caption;
			Label(Caption,X+54,RowY,NameW,TextH,Entry.TextColor);
		}
		BodyInk = (Entry.bPrivate || Entry.bTeam || Entry.PlayerID < 0) ? Entry.TextColor : Bright;
		Label(Rows[Start+I].Text,BodyX,RowY,BodyW,TextH,BodyInk);
	}
	if(Rows.Length == 0)
		Label("No messages yet",X+16,Y+8,W-32,20,Dim);
	ScrollBar(X+W-14,Y+5,ViewRows*RowH,Rows.Length,ViewRows,Start);
	if(MaxBack > 0)
		Region('History',0,X+W-20,Y+5,18,ViewRows*RowH);
	if(Unread > 0)
		Button('Latest',0,Unread$" NEW",X+W-130,Bottom-70,109,25,true);

	if(Notice != "")
		Label(Notice,X+380,Y-35,W-395,23,SelectedInk);
	Rect(X+8,Bottom-38,W-119,30,Highlight);
	Region('Edit',0,X+8,Bottom-38,W-119,30);
	Caption = Channel == 2 ? "Private" : (Channel == 1 ? "Team" : "All");
	if(PC.WorldInfo.NetMode == NM_Standalone)
		Caption = "Chat is available in multiplayer";
	else if(bEditing)
		Caption $= "  " $ EditLine(Draft,Caret,Max(12,int((W-195)/10)));
	else if(Draft != "")
		Caption $= "  " $ Draft;
	else if(bCompact && !Rx_GRI(PC.WorldInfo.GRI).GetMapVoteStarted() && PC.PlayerReplicationInfo.bAdmin)
		Caption = "Enter /BeginMapVote to start voting";
	else
		Caption $= "  -  Press Enter to chat";
	Label(Caption,X+15,Bottom-35,W-135,23,Bright);
	Button('Send',0,"SEND",X+W-102,Bottom-38,94,30,false,PC.WorldInfo.NetMode==NM_Standalone);
}

function Send()
{
	if(PC.WorldInfo.NetMode == NM_Standalone)
		return;
	if(Draft == "")
	{
		bEditing = !bEditing;
		return;
	}
	if(Channel == 2 && FilterID >= 0 && PersonIndex() == -1)
	{
		Notice = "That player has left the match.";
		return;
	}

	if(bCompact && Draft ~= "/BeginMapVote" && PC.PlayerReplicationInfo.bAdmin &&
		!Rx_GRI(PC.WorldInfo.GRI).GetMapVoteStarted())
		PC.BeginMapVote();
	else if(Channel == 2 && FilterID == -1)
		PC.PMHost(Draft);
	else if(Channel == 2)
		PC.PrivateMessage(FilterID,Draft);
	else if(Channel == 1)
		PC.TeamSay(Draft);
	else
		PC.Say(Draft);
	CancelEdit();
	ScrollBack = 0;
}

function CancelEdit()
{
	Draft = "";
	Caret = 0;
	bEditing = false;
	Notice = "";
}

function bool HandleChar(string Ch)
{
	if(!bEditing)
		return false;
	InsertChar(Ch,Draft,Caret,128);
	return true;
}

function bool HandleKey(name Key)
{
	local int I;
	if(Key == 'Escape' && bEditing)
	{
		CancelEdit();
		return true;
	}
	if(Key == 'Enter')
	{
		Send();
		return true;
	}
	if(Key == 'Tab' && !bCompact)
	{
		SetChannel((Channel+1)%3);
		return true;
	}
	if(Key == 'MouseScrollUp' || Key == 'MouseScrollDown')
	{
		I = Key == 'MouseScrollUp' ? -3 : 3;
		if(!bCompact && PointerX >= PeopleLeft)
			PlayerOffset += I;
		else
			ScrollBack -= I;
		return true;
	}
	if(Key == 'PageUp' || Key == 'PageDown')
	{
		ScrollBack += (Key == 'PageUp' ? ViewRows : -ViewRows);
		return true;
	}
	if(bEditing)
	{
		EditKey(Key,Draft,Caret);
		return true;
	}
	if(Channel == 2 && (Key == 'Up' || Key == 'Down'))
	{
		I = Clamp(PersonIndex()+(Key == 'Up' ? -1 : 1),-1,People.Length-1);
		SetChannel(2,I < 0 ? -1 : People[I].PlayerID);
		PlayerOffset = ScrollTo(PlayerOffset,I+1,People.Length+1,PlayerRows);
		return true;
	}
	return false;
}

function bool Click(int MX, int MY)
{
	local name Action;
	local int Index;
	if(!Pick(MX,MY,Action,Index))
		return false;
	switch(Action)
	{
		case 'Channel': SetChannel(Index); break;
		case 'Player':
			if(Index < 0)
				SetChannel(2);
			else if(Index<People.Length && People[Index]!=None)
				SetChannel(2,People[Index].PlayerID);
			break;
		case 'PeopleScroll': PlayerOffset=ScrollPosition(Action,People.Length+1,PlayerRows); break;
		case 'History': ScrollBack=Max(0,Rows.Length-ViewRows-ScrollPosition(Action,Rows.Length,ViewRows)); break;
		case 'Latest': ScrollBack=0; break;
		case 'Edit': bEditing=PC.WorldInfo.NetMode!=NM_Standalone; break;
		case 'Send': Send(); break;
	}
	return true;
}

defaultproperties
{
	FilterID=-1
	bRefresh=true
}
