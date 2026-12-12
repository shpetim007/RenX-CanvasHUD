/**
 * Shared drawing and pointer coordinates for Canvas screens. Views lay out
 * controls in a 1366 x 768 area. A single transform handles letterboxing,
 * wide screens and UI scaling, including hit testing and slider drags.
 */
class Rx_HUD_CanvasView extends Rx_Hud_Component abstract;

struct CanvasControl
{
	var name Action;
	var int Index;
	var float X, Y, W, H;
	var bool bButton;
};

var array<CanvasControl> Controls;
var float Unit, LeftEdge, TopEdge, PointerX, PointerY, FontHeight;
var Font MenuFont;
var FontRenderInfo TextStyle;
var Texture2D CursorArt;
var UISoundTheme ClickTheme;
var Color Ink, Dim, Bright, SelectedInk, DisabledInk, Border, Backdrop, Highlight;
var bool bHasStyle, bPointerDown;
var Rx_Controller PC;

function Update(float DeltaTime, Rx_HUD HUD)
{
	Super.Update(DeltaTime, HUD);
	PC = Rx_Controller(HUD.PlayerOwner);
	if(Canvas == None || PC == None)
		return;
	SetViewScale(1.0);
	if(!bHasStyle)
	{
		TextStyle = Canvas.CreateFontRenderInfo(false, true);
		bHasStyle = true;
	}
}

function SetViewScale(float Multiplier, optional float OffsetX, optional float OffsetY)
{
	local float W, H;
	local Rx_PlayerInput InputDevice;

	Unit = FMax(0.01, FMin(Canvas.SizeX/1366.0, Canvas.SizeY/768.0)*Multiplier);
	W = 1366*Unit;
	H = 768*Unit;
	LeftEdge = FClamp((Canvas.SizeX-W)*0.5 + OffsetX*Unit, 0, FMax(0,Canvas.SizeX-W));
	TopEdge = FClamp((Canvas.SizeY-H)*0.5 + OffsetY*Unit, 0, FMax(0,Canvas.SizeY-H));
	InputDevice = Rx_PlayerInput(PC.PlayerInput);
	if(InputDevice != None)
	{
		InputDevice.setRenxHudSize(Canvas.SizeX, Canvas.SizeY);
		SetPointer(InputDevice.MousePosition.X,InputDevice.MousePosition.Y);
	}
}

function SetPointer(int MX, int MY)
{
	if(Unit <= 0)
		return;
	PointerX = (MX-LeftEdge)/Unit;
	PointerY = (MY-TopEdge)/Unit;
}

function BeginView()
{
	local float XL;
	Controls.Length = 0;
	Canvas.Font = MenuFont;
	if(FontHeight <= 0)
	{
		Canvas.TextSize("Ag", XL, FontHeight);
		FontHeight = FMax(1,FontHeight);
	}
}

function bool Inside(float X, float Y, float W, float H)
{
	return PointerX >= X && PointerX < X+W && PointerY >= Y && PointerY < Y+H;
}

function bool Region(name Action, int Index, float X, float Y, float W, float H, optional bool bButton)
{
	local CanvasControl Item;
	Item.Action = Action;
	Item.bButton = bButton;
	Item.Index = Index;
	Item.X = X;
	Item.Y = Y;
	Item.W = W;
	Item.H = H;
	Controls.AddItem(Item);
	return Inside(X,Y,W,H);
}

function bool Pick(int MX, int MY, out name Action, out int Index)
{
	local int I;
	SetPointer(MX, MY);
	// Later controls are on top, e.g. a dropdown over a row.
	for(I=Controls.Length-1; I>=0; --I)
	{
		if(Inside(Controls[I].X, Controls[I].Y, Controls[I].W, Controls[I].H))
		{
			if(Controls[I].bButton && ClickTheme!=None && PC!=None)
				ClickTheme.ProcessSoundEvent('buttonClick',PC);
			Action = Controls[I].Action;
			Index = Controls[I].Index;
			return true;
		}
	}
	return false;
}

function Cover(Color C)
{
	Canvas.SetDrawColor(C.R,C.G,C.B,C.A);
	Canvas.SetPos(0,0);
	Canvas.DrawRect(Canvas.SizeX,Canvas.SizeY);
}

function Rect(float X, float Y, float W, float H, Color C)
{
	if(W <= 0 || H <= 0)
		return;
	Canvas.SetDrawColor(C.R,C.G,C.B,C.A);
	Canvas.SetPos(LeftEdge+X*Unit,TopEdge+Y*Unit);
	Canvas.DrawRect(FMax(1,W*Unit),FMax(1,H*Unit));
}

function Panel(float X, float Y, float W, float H, optional bool bPlain)
{
	Rect(X,Y,W,H,Backdrop);
	if(bPlain)
		return;
	if(W>=340 && H>=150)
		Picture(Texture2D'RenXResources.ViewStackBG_4Image',X,Y,W,H,false,0.26);
	Rect(X,Y,W,1,Border);
	Rect(X,Y+H-1,W,1,Border);
}

function Picture(Texture T, float X, float Y, float W, float H, optional bool bFit, optional float Opacity=1.0)
{
	local float Factor;
	if(T == None || T.GetSurfaceWidth() <= 0 || T.GetSurfaceHeight() <= 0 || W<=0 || H<=0)
		return;
	if(bFit)
	{
		Factor = FMin(W / T.GetSurfaceWidth(),H / T.GetSurfaceHeight());
		X += (W - T.GetSurfaceWidth()*Factor)*0.5;
		Y += (H - T.GetSurfaceHeight()*Factor)*0.5;
		W = T.GetSurfaceWidth()*Factor;
		H = T.GetSurfaceHeight()*Factor;
	}
	Canvas.SetDrawColor(255,255,255,byte(255*Opacity));
	Canvas.SetPos(LeftEdge+X*Unit, TopEdge+Y*Unit);
	Canvas.DrawTile(T,W*Unit,H*Unit,0,0,T.GetSurfaceWidth(),T.GetSurfaceHeight());
}

// X and Y specify the cell, not the baseline. Fit long names within it.
function Label(coerce string Text, float X, float Y, float W, float H, Color C, optional byte Alignment, optional float WidthScale=1.0)
{
	local float XL, YL, Scale, FitScale;
	if(Text == "" || W <= 0 || H <= 0)
		return;
	Canvas.Font = MenuFont;
	Scale = H*Unit/FMax(FontHeight,1);
	Canvas.TextSize(Text, XL, YL, Scale*WidthScale, Scale);
	FitScale = FMin(1.0, W*Unit/FMax(1,XL));
	if(FitScale < 0.7 && Len(Text)>6)
	{
		Text = Left(Text, Max(2, int(Len(Text)*FitScale/0.85)-2))$"...";
		Canvas.TextSize(Text,XL,YL,Scale*WidthScale,Scale);
		FitScale = FMin(1.0,W*Unit/FMax(1,XL));
	}
	XL *= FitScale;
	X = LeftEdge + X*Unit;
	if(Alignment == 1)
		X += (W*Unit-XL)*0.5;
	else if(Alignment == 2)
		X += W*Unit-XL;
	Canvas.SetDrawColor(C.R,C.G,C.B,C.A);
	Canvas.SetPos(Round(X),Round(TopEdge+Y*Unit));
	Canvas.DrawText(Text,false,Scale*FitScale*WidthScale,Scale,TextStyle);
}

function int Wrap(string Text, float W, float H, out array<string> Lines, optional int MaxLines=16)
{
	Canvas.Font = MenuFont;
	return WrapText(Canvas,Text,W*Unit,H*Unit/FMax(FontHeight,1),Lines,MaxLines);
}

// Use the caller's font and measured pixel width for both menus and HUD text.
static function int WrapText(Canvas C, string Text, float Width, float Scale,
	out array<string> Lines, int MaxLines)
{
	local int Lo, Hi, Midpoint, BreakAt;
	local float XL, YL;

	Lines.Length = 0;
	if(Width <= 0 || Scale <= 0)
		return 0;
	while(Text != "" && Lines.Length < MaxLines)
	{
		C.TextSize(Text,XL,YL,Scale,Scale);
		if(XL <= Width)
		{
			Lines.AddItem(Text);
			break;
		}
		Lo = 1;
		Hi = Len(Text);
		while(Lo < Hi)
		{
			Midpoint = (Lo+Hi+1)/2;
			C.TextSize(Left(Text,Midpoint),XL,YL,Scale,Scale);
			if(XL <= Width)
				Lo = Midpoint;
			else
				Hi = Midpoint-1;
		}
		BreakAt = InStr(Left(Text,Lo+1)," ",true);
		if(BreakAt <= 0)
			BreakAt = Lo;
		Lines.AddItem(Left(Text,BreakAt));
		Text = Mid(Text,BreakAt);
		while(Left(Text,1) == " ")
			Text = Mid(Text,1);
	}
	return Lines.Length;
}

function Paragraph(string Text, float X, float Y, float W, float H, float RowH, Color C)
{
	local array<string> Lines;
	local int I;
	Wrap(Text,W,RowH,Lines,int(H/RowH));
	for(I=0; I<Lines.Length; ++I)
		Label(Lines[I],X,Y+I*RowH,W,RowH,C);
}

// Keep the full-height pointer targets as the text and decoration get
// lighter. An underline distinguishes the current page from keyboard focus.
function bool Navigation(int Index, string Title, float X, float Y, float W,
	bool bSelected, optional bool bFocused, optional bool bDisabled)
{
	local bool bHover;
	local Color C;

	bHover = !bDisabled && Region('Nav',Index,X,Y,W,42,true);
	C = bDisabled ? DisabledInk : ((bSelected || bHover || bFocused) ? Bright : Ink);
	if(bHover || bFocused)
		Picture(Texture2D'RenXResources.BG_Up',X,Y+2,W,38,false,0.46);
	if(bSelected || bHover || bFocused)
		Rect(X+9,Y+39,W-18,2,bSelected ? SelectedInk : MakeColor(112,228,255,255));
	Label(Title,X+6,Y+8,W-12,25,C,1,0.92);
	return bHover;
}

function Button(name Action, int Index, string Title, float X, float Y, float W, float H,
	optional bool bSelected, optional bool bDisabled, optional bool bSmall)
{
	local bool bHover;
	local Color TextColor, Fill;
	local float TextH;

	bHover = !bDisabled && Region(Action,Index,X,Y,W,H,true);
	TextColor = bDisabled ? DisabledInk : ((bSelected || bHover) ? Bright : Ink);
	Fill = bDisabled ? MakeColor(29,43,53,128) : MakeColor(16,47,65,189);
	if(bSelected || bHover)
		Fill = bHover ? MakeColor(39,113,144,221) : MakeColor(27,78,103,229);
	Rect(X+1,Y+1,W-2,H-2,Fill);
	if(bSelected || bHover)
		Rect(X+1,Y+H-3,W-2,2,bSelected ? SelectedInk : Ink);
	TextH = bSmall ? FMin(19,H*0.68) : FMin(23,H*0.67);
	Label(Title,X+6,Y+(H-TextH)*0.5,W-12,TextH,TextColor,1,0.94);
}

// A modal replaces the hit list, including controls underneath the cover.
function Dialog(string Title, string Body, string Accept, optional string Cancel,
	optional bool bConfirm, optional string Field, optional bool bInput, optional float Progress=-1.0)
{
	Controls.Length = 0;
	Cover(MakeColor(2,7,13,184));
	Panel(389,250,588,268);
	Rect(391,252,584,50,Highlight);
	Label(Title,406,257,554,39,Bright,1);
	Paragraph(Body,417,320,532,bInput ? 54 : (Progress>=0 ? 78 : 109),26,Ink);
	if(bInput)
	{
		Rect(417,384,532,40,Highlight);
		Label(Field,426,388,515,30,Bright);
		Region('DialogField',0,417,384,532,40);
	}
	else if(Progress>=0)
	{
		Rect(417,410,532,13,Border);
		Rect(418,411,530,11,Backdrop);
		Rect(419,412,528*FMin(Progress,1),9,Bright);
	}
	if(Cancel == "")
		Button('Accept',0,Accept,578,453,210,42,true);
	else
	{
		Button('Accept',0,Accept,447,453,226,42,bConfirm);
		Button('Cancel',0,Cancel,694,453,226,42,!bConfirm);
	}
}

function ScrollBar(float X, float Y, float H, int Count, int PageSize, int First)
{
	local float ThumbH;
	Rect(X,Y,9,H,Backdrop);
	Rect(X,Y,1,H,Border);
	Rect(X+8,Y,1,H,Border);
	if(Count <= PageSize || Count == 0)
		return;
	ThumbH = FMax(12,H*PageSize/Count);
	Rect(X+2,Y+(H-ThumbH)*First/FMax(1,Count-PageSize),5,ThumbH,Ink);
}

// Center the thumb on a track click, including the first and last pages.
function int ScrollPosition(name Action, int Count, int PageSize)
{
	local int I;
	local float ThumbH;

	I = Controls.Find('Action',Action);
	if(I<0 || Count<=PageSize || Controls[I].H<=0)
		return 0;
	ThumbH = FMax(12,Controls[I].H*PageSize/Count);
	return Round((Count-PageSize)*FClamp((PointerY-Controls[I].Y-ThumbH*0.5)/FMax(1,Controls[I].H-ThumbH),0,1));
}

function DrawCursor()
{
	Picture(CursorArt,PointerX-16,PointerY-13,50,50);
}

static function name MenuKey(name Key)
{
	switch(Key)
	{
		case 'XboxTypeS_DPad_Up': case 'Gamepad_LeftStick_Up': return 'Up';
		case 'XboxTypeS_DPad_Down': case 'Gamepad_LeftStick_Down': return 'Down';
		case 'XboxTypeS_DPad_Left': case 'Gamepad_LeftStick_Left': return 'Left';
		case 'XboxTypeS_DPad_Right': case 'Gamepad_LeftStick_Right': return 'Right';
		case 'XboxTypeS_A': return 'Enter';
		case 'XboxTypeS_B': case 'XboxTypeS_Back': return 'Escape';
		case 'XboxTypeS_LeftShoulder': return 'PageUp';
		case 'XboxTypeS_RightShoulder': return 'PageDown';
	}
	return Key;
}

// Text arrives through the native character delegate. Key names are used
// only for editing so keyboard layout, shift and punctuation remain intact.
static function bool EditKey(name Key, out string Value, out int Caret)
{
	Caret = Clamp(Caret,0,Len(Value));
	switch(Key)
	{
		case 'BackSpace':
			if(Caret>0)
			{
				Value=Left(Value,Caret-1)$Mid(Value,Caret);
				--Caret;
			}
			break;
		case 'Delete': Value=Left(Value,Caret)$Mid(Value,Caret+1); break;
		case 'Left': Caret=Max(0,Caret-1); break;
		case 'Right': Caret=Min(Len(Value),Caret+1); break;
		case 'Home': Caret=0; break;
		case 'End': Caret=Len(Value); break;
		default: return false;
	}
	return true;
}

static function InsertChar(string Ch, out string Value, out int Caret, int Limit)
{
	if(IsPrintable(Ch) && Len(Value)<Limit)
	{
		Caret=Clamp(Caret,0,Len(Value));
		Value=Left(Value,Caret)$Ch$Mid(Value,Caret);
		++Caret;
	}
}

function string EditLine(string Value, int Caret, int Width, optional bool bSecret)
{
	local string Display;
	local int I, Start;

	if(bSecret)
	{
		for(I=0; I<Len(Value); ++I)
			Display $= "*";
	}
	else
		Display = Value;
	Start=Max(0,Caret-Width+2);
	Display = Mid(Display,Start,Width);
	if(Caret>=0 && (RenxHud.WorldInfo.RealTimeSeconds % 1.0)<0.58)
		Display=Left(Display,Caret-Start)$"|"$Mid(Display,Caret-Start);
	return Display;
}

static function bool IsPrintable(string Ch)
{
	return Len(Ch)==1 && Asc(Ch)>=32 && Asc(Ch)!=127;
}

static function int ScrollTo(int Current, int FocusIndex, int Count, int PageSize)
{
	return Clamp(Min(FocusIndex,Max(Current,FocusIndex-PageSize+1)),0,Max(0,Count-PageSize));
}

defaultproperties
{
	MenuFont=Font'RX_HUD_Canvas.pt_menu.ArenaCondensedBoldDFA'
	ClickTheme=UISoundTheme'RenXFrontEnd.Sounds.SoundTheme'
	CursorArt=Texture2D'RenXFrontEnd.Cursor'
	Ink=(R=211,G=232,B=244,A=255)
	Dim=(R=149,G=185,B=205,A=255)
	Bright=(R=245,G=251,B=255,A=255)
	SelectedInk=(R=255,G=98,B=85,A=255)
	DisabledInk=(R=130,G=141,B=151,A=200)
	Border=(R=148,G=203,B=225,A=105)
	Backdrop=(R=5,G=15,B=25,A=201)
	Highlight=(R=60,G=159,B=201,A=78)
}
