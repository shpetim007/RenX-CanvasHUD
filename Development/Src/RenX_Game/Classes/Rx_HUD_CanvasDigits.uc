/** Batches a seven-segment readout into two draw calls, including its shadow.
 * Rebuild a field only when its value or geometry changes. */
class Rx_HUD_CanvasDigits extends Object;

enum EReadout
{
	CD_Health, CD_Armor, CD_Ammo, CD_Reserve, CD_PersonalScore
};

struct DigitMesh
{
	var int Value;
	var float X, Y, H;
	var array<CanvasUVTri> Faces;
	var array<CanvasUVTri> Shadow;
};

var DigitMesh Fields[5];
var byte Segments[10];
var Texture2D White;

// Each end of a segment tapers so adjacent strokes stay distinct.
function Stroke(out array<CanvasUVTri> Faces, out int N, float X, float Y, float Length,
	float Thickness, optional bool bVertical)
{
	local Vector2D A, B, C, D, E, F, Along, Across;
	A.X = X;
	A.Y = Y;
	if(bVertical)
	{
		Along.Y = 1;
		Across.X = -Thickness*0.5;
	}
	else
	{
		Along.X = 1;
		Across.Y = Thickness*0.5;
	}
	D = A+Along*Length;
	Along *= Thickness*0.47;
	B = A+Along-Across;
	C = D-Along-Across;
	E = D-Along+Across;
	F = A+Along+Across;

	Faces[N].V0_Pos = A;
	Faces[N].V1_Pos = B;
	Faces[N].V2_Pos = C;
	++N;
	Faces[N].V0_Pos = A;
	Faces[N].V1_Pos = C;
	Faces[N].V2_Pos = D;
	++N;
	Faces[N].V0_Pos = A;
	Faces[N].V1_Pos = D;
	Faces[N].V2_Pos = E;
	++N;
	Faces[N].V0_Pos = A;
	Faces[N].V1_Pos = E;
	Faces[N].V2_Pos = F;
	++N;
}

function Build(out DigitMesh Mesh, int Value, string Text, float X, float Y, float H)
{
	local float T, L, R, Top, HalfH, Gap;
	local int I, Flags, N, Digit;
	local Vector2D Offset;
	Mesh.Value = Value;
	Mesh.X = X;
	Mesh.Y = Y;
	Mesh.H = H;
	Mesh.Faces.Length = Len(Text)*28;
	T = FMax(1,H*0.135);
	Gap = FMax(0.4,H*0.024);
	Top = Y+T*0.5;
	HalfH = (H-T)*0.5;
	for(I=0; I<Len(Text); ++I)
	{
		Digit = Asc(Mid(Text,I,1))-48;
		Flags = Digit<0 ? 64 : int(Segments[Digit]);
		L = X+T*0.5;
		R = X+H*0.64-T*0.5;
		if((Flags & 1)!=0)  Stroke(Mesh.Faces,N,L+Gap,Top,R-L-2*Gap,T);
		if((Flags & 2)!=0)  Stroke(Mesh.Faces,N,R,Top+Gap,HalfH-2*Gap,T,true);
		if((Flags & 4)!=0)  Stroke(Mesh.Faces,N,R,Top+HalfH+Gap,HalfH-2*Gap,T,true);
		if((Flags & 8)!=0)  Stroke(Mesh.Faces,N,L+Gap,Top+2*HalfH,R-L-2*Gap,T);
		if((Flags & 16)!=0) Stroke(Mesh.Faces,N,L,Top+HalfH+Gap,HalfH-2*Gap,T,true);
		if((Flags & 32)!=0) Stroke(Mesh.Faces,N,L,Top+Gap,HalfH-2*Gap,T,true);
		if((Flags & 64)!=0) Stroke(Mesh.Faces,N,L+Gap,Top+HalfH,R-L-2*Gap,T);
		X += H*0.78;
	}
	Mesh.Faces.Length = N;
	Mesh.Shadow = Mesh.Faces;
	Offset.X = FMax(1,H*0.05);
	Offset.Y = Offset.X;
	for(I=0; I<N; ++I)
	{
		Mesh.Shadow[I].V0_Pos += Offset;
		Mesh.Shadow[I].V1_Pos += Offset;
		Mesh.Shadow[I].V2_Pos += Offset;
	}
}

function Paint(Canvas C, EReadout Slot, int Value, float X, float Y, float MaxW, float H,
	Color Tint, optional bool bRight)
{
	local float Width, FitH;
	local string Text;
	local Color ShadowColor;

	Text = string(Value);
	Width = Len(Text)*0.78-0.14;
	FitH = FMin(H,MaxW/Width);
	if(bRight)
		X -= FitH*Width;
	Y += H-FitH;
	if(Fields[Slot].Value!=Value || Fields[Slot].X!=X || Fields[Slot].Y!=Y || Fields[Slot].H!=FitH)
		Build(Fields[Slot],Value,Text,X,Y,FitH);

	ShadowColor.A = 175;
	C.SetDrawColor(0,0,0,ShadowColor.A);
	C.DrawTris(White,Fields[Slot].Shadow,ShadowColor);
	C.SetDrawColor(Tint.R,Tint.G,Tint.B,Tint.A);
	C.DrawTris(White,Fields[Slot].Faces,Tint);
}

defaultproperties
{
	White=Texture2D'EngineResources.WhiteSquareTexture'
	Segments(0)=63
	Segments(1)=6
	Segments(2)=91
	Segments(3)=79
	Segments(4)=102
	Segments(5)=109
	Segments(6)=125
	Segments(7)=7
	Segments(8)=127
	Segments(9)=111
}
