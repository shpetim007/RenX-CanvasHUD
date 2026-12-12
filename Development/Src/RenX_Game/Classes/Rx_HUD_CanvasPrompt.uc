/** Inline gameplay editor. Text goes directly to the existing chat or vote
 * handler. Keep the player's command console separate from UI text entry. */
class Rx_HUD_CanvasPrompt extends Rx_HUD_CanvasView;

var name Channel;
var string Title, Draft, Hint, ErrorText, VotePrompt;
var int Caret;
var float OpenTime;
var Rx_VoteMenuChoice Vote;
var bool bNumeric;

function Open(Rx_HUD HUD, name Kind, string Question)
{
	Update(0,HUD);
	Channel = Kind;
	OpenTime = HUD.WorldInfo.RealTimeSeconds;
	Hint = "ENTER  SEND     ESC  CANCEL";
	switch(Channel)
	{
		case 'Say': Title = "ALL"; break;
		case 'TeamSay': Title = "TEAM"; break;
		case 'PMHost': Title = "HOST"; break;
		case 'PrivateSay':
			Title = "PRIVATE";
			Hint = "PLAYER ID OR NAME, THEN MESSAGE     ESC  CANCEL";
			break;
		case 'Vote':
			Vote = PC.VoteHandler.VoteChoice;
			Title = "VOTE";
			VotePrompt = Question;
			Hint = Question;
			bNumeric = Left(Question,6) ~= "Amount";
			break;
	}
}

function bool Active()
{
	return PC!=None && (Channel!='Vote' || (PC.VoteHandler!=None &&
		Vote!=None && Vote==PC.VoteHandler.VoteChoice));
}

function Render()
{
	local float X, Y, W;
	if(!Active())
	{
		RenxHud.CanvasPrompt = None;
		return;
	}
	BeginView();
	// Leave the radar, team strip and inventory visible while typing.
	W = 650;
	X = (1366-W)*0.5;
	Y = 454;
	Panel(X,Y,W,78);
	Rect(X,Y,W,2,Ink);
	Label(Title,X+12,Y+8,90,28,Ink);
	Rect(X+108,Y+7,W-119,32,Highlight);
	Label(EditLine(Draft,Caret,44),X+117,Y+9,W-139,27,Bright);
	Label(ErrorText!="" ? ErrorText : Hint,X+12,Y+45,W-24,24,ErrorText!="" ? SelectedInk : Dim);
}

function HandleChar(string Ch)
{
	// A vote choice opens on the number key's press, before its character.
	if(Channel=='Vote' && PC.WorldInfo.RealTimeSeconds==OpenTime && Asc(Ch)>=48 && Asc(Ch)<=57)
		return;
	if(bNumeric && (Asc(Ch)<48 || Asc(Ch)>57))
		return;
	InsertChar(Ch,Draft,Caret,bNumeric ? 3 : 128);
	ErrorText = "";
}

function HandleKey(name Key)
{
	if(!Active())
	{
		RenxHud.CanvasPrompt = None;
		return;
	}
	if(Key=='Escape')
	{
		RenxHud.CanvasPrompt = None;
		if(Channel=='Vote')
			PC.DisableVoteMenu();
	}
	else if(Key=='Enter')
		Send();
	else if(EditKey(Key,Draft,Caret))
		ErrorText = "";
}

function Send()
{
	local string Text, Recipient;
	local int Space;
	local Rx_PRI Target;
	Text = Draft;
	while(Left(Text,1)==" ")
		Text = Mid(Text,1);
	if(Text=="")
	{
		if(Channel!='Vote')
			RenxHud.CanvasPrompt = None;
		return;
	}

	switch(Channel)
	{
		case 'Vote':
			if(bNumeric && (int(Text)<1 || int(Text)>128))
			{
				ErrorText = "Enter a number from 1 to 128.";
				return;
			}
			if(Rx_VoteMenuChoice_MineBan(Vote)!=None || Rx_VoteMenuChoice_Commander(Vote)!=None)
			{
				Target = PC.ParsePlayer(Text,ErrorText);
				if(Target==None)
					return;
			}
			// Existing choices parse the prompt after the first exec token.
			RenxHud.CanvasPrompt = None;
			// The commander choice strips 33 characters for a 32-character prefix.
			if(Rx_VoteMenuChoice_Commander(Vote)!=None)
				Text = " "$Text;
			PC.VoteSpecificConsoleCommand(Mid(VotePrompt,InStr(VotePrompt," ")+1)$Text);
			return;
		case 'PrivateSay':
			Space = InStr(Text," ");
			if(Left(Text,1)=="\"")
			{
				Space = InStr(Mid(Text,1),"\" ")+2;
				if(Space<=2)
					Space = -1;
				else
					Recipient = Mid(Text,1,Space-2);
			}
			else if(Space>0)
				Recipient = Left(Text,Space);
			if(Recipient=="" || Space>=Len(Text)-1)
			{
				ErrorText = "Enter a player ID or name followed by your message.";
				return;
			}
			if(Recipient~="Host")
				PC.PMHost(Mid(Text,Space+1));
			else
			{
				Target = PC.ParsePlayer(Recipient,ErrorText);
				if(Target==None)
					return;
				PC.PrivateMessage(Target.PlayerID,Mid(Text,Space+1));
			}
			break;
		case 'TeamSay': PC.TeamSay(Text); break;
		case 'PMHost': PC.PMHost(Text); break;
		case 'Say': PC.Say(Text); break;
	}
	RenxHud.CanvasPrompt = None;
}
