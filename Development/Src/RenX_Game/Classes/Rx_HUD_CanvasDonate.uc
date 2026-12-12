/** Pause-menu credit transfers. The server retains the final say on balance and cooldowns. */
class Rx_HUD_CanvasDonate extends Rx_HUD_CanvasView;

const VisiblePlayers = 14;

var array<Rx_PRI> Recipients;
var int RecipientID, First, Caret, Balance, PendingBalance, ConfirmAmount, ActionIndex;
var string Amount, Feedback;
var float SentTime;
var bool bEntry, bConfirm;

function Update(float DeltaTime, Rx_HUD HUD)
{
	local PlayerReplicationInfo PRI;
	Super.Update(DeltaTime,HUD);
	Recipients.Length = 0;
	if(PC == None || HUD.WorldInfo.GRI == None)
		return;
	Balance = Max(0,int(PC.GetCredits()));
	foreach HUD.WorldInfo.GRI.PRIArray(PRI)
	{
		if(Eligible(Rx_PRI(PRI)))
			Recipients.AddItem(Rx_PRI(PRI));
	}
	First = Clamp(First,0,Max(0,Recipients.Length-VisiblePlayers));
	if(RecipientID != -1 && Selection() < 0)
	{
		RecipientID = -1;
		Feedback = "The selected teammate is no longer available.";
	}
	if(PendingBalance > 0)
	{
		if(Balance < PendingBalance)
		{
			Feedback = "Your credit balance has been updated.";
			PendingBalance = 0;
		}
		else if(PC.WorldInfo.RealTimeSeconds-SentTime > 4)
		{
			Feedback = "No transfer confirmed. Check server messages.";
			PendingBalance = 0;
		}
	}
}

function bool Eligible(Rx_PRI PRI)
{
	return PRI != None && PRI != PC.PlayerReplicationInfo && !PRI.bBot && !PRI.bIsScripted
		&& !PRI.bOnlySpectator && PRI.GetTeamNum()<2 && PRI.GetTeamNum() == PC.GetTeamNum();
}

function int Selection()
{
	local int I;
	for(I=0; I<Recipients.Length; ++I)
		if(Recipients[I] != None && Recipients[I].PlayerID == RecipientID)
			return I;
	return -1;
}

function string Validate(int Credits, bool bPersonal)
{
	if(PC.PlayerReplicationInfo == None || PC.PlayerReplicationInfo.bOnlySpectator ||
		PC.GetTeamNum()>=2 || PC.WorldInfo.GRI.bMatchIsOver)
		return "You must be playing on a team.";
	if(Recipients.Length == 0)
		return "There are no other human teammates.";
	if(PendingBalance>0)
		return "Waiting for the server...";
	if(Credits<=0)
		return "Enter a positive number of credits.";
	if(Credits > int(PC.GetCredits()))
		return "You do not have enough credits.";
	if(bPersonal)
	{
		if(Selection()<0 || !Eligible(Recipients[Selection()]))
			return "Select a teammate on the left.";
		if(PC.WorldInfo.TimeSeconds-PC.PlayerReplicationInfo.CreationTime<=120)
			return "Individual gifts unlock two minutes after joining.";
	}
	return "";
}

function Render()
{
	local int I, Item;
	local float Y;
	local string Hint, Caption;
	local Rx_PRI PRI;
	local bool bIndividual, bTeam, bAll;

	BeginView();
	Panel(281,133,376,490);
	Rect(284,137,370,35,Highlight);
	Label("#",290,143,34,23,Ink,1);
	Label("PLAYER",330,143,195,23,Ink);
	Label("CREDITS",534,143,102,23,Ink,2);
	if(Recipients.Length == 0)
		Label("No eligible teammates",295,201,353,24,Dim,1);
	for(I=0; I<VisiblePlayers && I+First<Recipients.Length; ++I)
	{
		Item = I+First;
		PRI = Recipients[Item];
		Y = 177+31*I;
		if(Region('Recipient',PRI.PlayerID,285,Y,353,30) || PRI.PlayerID==RecipientID)
			Rect(285,Y,353,30,Highlight);
		Label(Item+1,290,Y+1,34,25,Ink,1);
		Label(PRI.GetHumanReadableName(),330,Y+1,212,25,Bright);
		Label(int(PRI.GetCredits()),547,Y+1,86,25,Ink,2);
	}
	ScrollBar(642,176,433,Recipients.Length,VisiblePlayers,First);
	if(Recipients.Length>VisiblePlayers)
		Region('Roster',0,638,176,16,433);

	Panel(713,201,395,371);
	Label("YOUR CREDITS     "$Balance,736,220,348,34,Bright);
	Label("How many credits to donate?",736,258,348,28,Ink);
	Rect(739,301,344,41,bEntry ? Highlight : Backdrop);
	Region('Amount',0,739,301,344,41);
	Caption = bEntry ? EditLine(Amount,Caret,9) : (Amount == "" ? "0" : Amount);
	Label(Caption,750,305,314,32,Bright);
	bIndividual = Validate(int(Amount),true)=="";
	bTeam = Validate(int(Amount),false)=="";
	bAll = Validate(Balance,false)=="";
	Button('Give',0,"DONATE TO PLAYER",740,360,342,37,!bEntry && ActionIndex==0,!bIndividual,true);
	Button('Give',1,"DONATE TO TEAM",740,402,342,37,!bEntry && ActionIndex==1,!bTeam,true);
	Button('Give',2,"DONATE ALL TO TEAM",740,444,342,37,!bEntry && ActionIndex==2,!bAll,true);
	Hint = Feedback;
	if(Hint == "")
		Hint = Validate(ActionIndex==2 ? Balance : int(Amount), ActionIndex==0);
	if(Hint == "")
		Hint = "The server checks donation limits.";
	Paragraph(Hint,737,496,350,64,23,Ink);
	if(ConfirmAmount>0)
		Dialog("DONATE TO TEAM","Give all "$ConfirmAmount$" credits to your teammates?", "DONATE ALL","CANCEL",bConfirm);
}

function Transfer(int Choice, optional bool bAccepted)
{
	local int Credits;
	ActionIndex = Choice;
	Credits = Choice==2 ? (bAccepted ? ConfirmAmount : Balance) : int(Amount);
	ConfirmAmount = 0;
	Feedback = Validate(Credits,Choice==0);
	if(Feedback != "")
		return;
	if(Choice == 2 && !bAccepted)
	{
		ConfirmAmount = Credits;
		bConfirm = false;
		return;
	}
	// Zero is the legacy transfer-all command. Never send it for an empty edit.
	if(Credits<=0)
		return;
	PendingBalance = int(PC.GetCredits());
	SentTime = PC.WorldInfo.RealTimeSeconds;
	if(Choice == 0)
		PC.DonateCredits(RecipientID,Credits);
	else
		PC.TeamDonate(Credits);
	Feedback = "Request sent for "$Credits$" credits.";
	Amount = "";
	Caret = 0;
	bEntry = false;
}

function bool HandleChar(string Ch)
{
	if(ConfirmAmount>0 || Asc(Ch)<48 || Asc(Ch)>57)
		return false;
	bEntry = true;
	Feedback = "";
	InsertChar(Ch,Amount,Caret,8);
	return true;
}

function bool HandleKey(name Key)
{
	local int I, Direction;
	if(ConfirmAmount>0)
	{
		if(Key=='Left' || Key=='Right' || Key=='Tab')
			bConfirm = !bConfirm;
		else if(Key=='Enter' && bConfirm)
			Transfer(2,true);
		else if(Key=='Escape' || Key=='Enter')
			ConfirmAmount = 0;
		return true;
	}
	if(Key=='MouseScrollUp' || Key=='MouseScrollDown' || Key=='PageUp' || Key=='PageDown')
	{
		Direction = (Key=='MouseScrollUp' || Key=='PageUp') ? -1 : 1;
		First += Direction*((Key=='PageUp' || Key=='PageDown') ? VisiblePlayers : 3);
		return true;
	}
	if(bEntry && Key=='Escape')
	{
		bEntry = false;
		return true;
	}
	if(bEntry && EditKey(Key,Amount,Caret))
	{
		Feedback = "";
		return true;
	}
	if(Key=='Tab')
	{
		if(!bEntry && ActionIndex==2)
			bEntry = true;
		else
		{
			ActionIndex = bEntry ? 0 : ActionIndex+1;
			bEntry = false;
		}
		return true;
	}
	if(Key=='Up' || Key=='Down')
	{
		if(Recipients.Length>0)
		{
			I = Clamp(Selection()+(Key=='Up' ? -1 : 1),0,Recipients.Length-1);
			RecipientID = Recipients[I].PlayerID;
			First = ScrollTo(First,I,Recipients.Length,VisiblePlayers);
			Feedback = "";
			ActionIndex = 0;
		}
		return true;
	}
	if(Key=='Enter')
	{
		if(bEntry)
			bEntry = false;
		else
			Transfer(ActionIndex);
		return true;
	}
	return false;
}

function bool Click(int MX, int MY)
{
	local name Action;
	local int Index;
	if(!Pick(MX,MY,Action,Index))
		return ConfirmAmount>0;
	bEntry = Action=='Amount';
	Feedback = "";
	switch(Action)
	{
		case 'Recipient': RecipientID=Index; ActionIndex=0; break;
		case 'Amount': Caret=Len(Amount); break;
		case 'Roster': First=ScrollPosition(Action,Recipients.Length,VisiblePlayers); break;
		case 'Give': Transfer(Index); break;
		case 'Accept': Transfer(2,true); break;
		case 'Cancel': ConfirmAmount=0; break;
	}
	return true;
}

defaultproperties
{
	RecipientID=-1
}
