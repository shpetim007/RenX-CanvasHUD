/** Server notices stay visible until acknowledged. Preserve the current menu
 * or in-progress chat draft behind the dialog, including during match results. */
class Rx_HUD_CanvasNotice extends Rx_HUD_CanvasView;

struct AdminNotice
{
	var string Body;
	var bool bWarning, bIdle;
};

const VisibleRows=10;
var array<AdminNotice> Notices;
var array<string> Lines;
var int First;

function Enqueue(string Body, bool bWarning)
{
	local AdminNotice Entry;
	local int Existing;
	Entry.Body = Repl(Repl(Body,Chr(13),""),Chr(10)," ");
	Entry.bWarning = bWarning;
	// Rx_Controller.KickWarning sends the same idle reminder every five
	// seconds with a new time. Acknowledge the latest update only once.
	Entry.bIdle = bWarning && InStr(Body,"You will be kicked in ")==0 &&
		InStr(Body," for being idle unless you show activity!")>0;
	if(Entry.bIdle)
	{
		Existing = Notices.Find('bIdle',true);
		if(Existing>=0)
		{
			Notices[Existing] = Entry;
			if(Existing==0)
			{
				Lines.Length = 0;
				First = 0;
			}
			return;
		}
	}
	Notices.AddItem(Entry);
}

function ReleaseFocus()
{
	local bool bKeepFocus;
	if(!bEnabled)
		return;
	bEnabled = false;
	bKeepFocus = RenxHud.bCanvasResultsActive ||
		(RenxHud.CanvasPauseMenu!=None && RenxHud.CanvasPauseMenu.bEnabled) ||
		(RenxHud.PTMovieCanvas!=None && RenxHud.PTMovieCanvas.bEnabled);
	if(Rx_PlayerInput(PC.PlayerInput)!=None)
	{
		RenxHud.SetInputCursorActiveNoDelay(bKeepFocus);
		RenxHud.SetDisableMovementInput(bKeepFocus);
	}
}

function Render()
{
	local int I, Rows;
	local float X, Y, W, H;
	local string Title;
	local Color TitleInk;

	if(PC==None || Canvas==None || Notices.Length==0)
		return;
	// A purchase terminal owns input until it closes. A resolution test
	// must keep its countdown and its revert button accessible.
	if(!RenxHud.bShowHUD || (RenxHud.PTMovie!=None && RenxHud.PTMovie.bMovieIsOpen) ||
		(RenxHud.PTMovieCanvas!=None && RenxHud.PTMovieCanvas.bEnabled) ||
		(RenxHud.CanvasPauseMenu!=None && RenxHud.CanvasPauseMenu.bEnabled &&
		 RenxHud.CanvasPauseMenu.SettingsMenu!=None && RenxHud.CanvasPauseMenu.SettingsMenu.bTesting))
	{
		ReleaseFocus();
		return;
	}
	if(!bEnabled)
	{
		bEnabled = true;
		if(RenxHud.CanvasPauseMenu!=None && RenxHud.CanvasPauseMenu.SettingsMenu!=None)
			RenxHud.CanvasPauseMenu.SettingsMenu.bPointerDown = false;
		RenxHud.ActivateCanvasInput();
		if(PC.Pawn!=None)
			PC.Pawn.StopFiring();
	}
	BeginView();
	if(Lines.Length==0)
		Wrap(Notices[0].Body,654,27,Lines,256);
	Rows = Min(Lines.Length,VisibleRows);
	First = Clamp(First,0,Max(0,Lines.Length-Rows));
	W = 732;
	H = 169+Max(3,Rows)*30;
	X = (1366-W)*0.5;
	Y = (768-H)*0.5;
	Title = Notices[0].bWarning ? "ADMIN WARNING" : "ADMIN MESSAGE";
	TitleInk = Notices[0].bWarning ? MakeColor(255,211,71,255) : Bright;
	Cover(MakeColor(2,7,13,190));
	Panel(X,Y,W,H);
	Rect(X+2,Y+2,W-4,52,Highlight);
	Label(Title,X+26,Y+9,W-52,36,TitleInk);
	if(Notices.Length>1)
		Label(Notices.Length$" PENDING",X+W-219,Y+14,190,27,Ink,2);
	for(I=0; I<Rows; ++I)
		Label(Lines[First+I],X+29,Y+76+I*30,654,27,Ink);
	if(Lines.Length>Rows)
	{
		ScrollBar(X+W-32,Y+76,Rows*30,Lines.Length,Rows,First);
		Region('Scroll',0,X+W-39,Y+76,24,Rows*30);
	}
	Rect(X+25,Y+H-76,W-50,1,Border);
	Label("Press Enter or A to continue",X+30,Y+H-54,395,25,Dim);
	Button('Accept',0,"ACKNOWLEDGE",X+W-265,Y+H-62,237,42,true);
	DrawCursor();
}

function HandleKey(name Key, int MX, int MY)
{
	local name Action;
	local int Index;
	if(Key=='LeftMouseButton')
	{
		if(!Pick(MX,MY,Action,Index))
			return;
		if(Action=='Scroll')
			First = ScrollPosition(Action,Lines.Length,VisibleRows);
		if(Action!='Accept')
			return;
		Key = 'Enter';
	}
	if(Key=='Enter')
	{
		Notices.Remove(0,1);
		Controls.Length = 0;
		Lines.Length = 0;
		First = 0;
		if(Notices.Length==0)
			ReleaseFocus();
	}
	else if(Key=='Up' || Key=='MouseScrollUp')
		--First;
	else if(Key=='Down' || Key=='MouseScrollDown')
		++First;
	else if(Key=='PageUp')
		First -= VisibleRows;
	else if(Key=='PageDown')
		First += VisibleRows;
}

defaultproperties
{
	bEnabled=false
}
