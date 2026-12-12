/** Tutorial art is one sheet of panels and icons. All text is drawn here.
 * Sheet coordinates use an 884 by 488 grid independent of texture resolution. */
class Rx_HUD_CanvasGuide extends Rx_HUD_CanvasView;

var Texture2D Sheet;
var int Page, Row;

function Header(string Text, float X, float Y, optional float H=15)
{
	Label(Text,126+X*1.26,84+Y*1.23,280,H*1.23,Bright,1);
}

function Item(int Column, float Y, string Title, string Body, optional bool bPair)
{
	local float X, IconW, TextX, TextY, W, H;

	if(Page!=0 && Page!=Column)
		return;
	X = 47 + (Column-1)*285;
	if(Column==2 && Y<200)
		X += 12;
	IconW = bPair ? 94 : 45;
	if(Page==0)
	{
		TextX = 126+(X+IconW+3)*1.26;
		TextY = 84+Y*1.23;
		W = (215-IconW)*1.26;
		Label(Title,TextX,TextY,W,17,Ink);
		Paragraph(Body,TextX,TextY+17,W,41,13.5,Bright);
	}
	else
	{
		TextY = 136+Row*73;
		if((Row%2)==1)
			Rect(192,TextY,982,71,Highlight);
		H = (Column==2 && Y<200) ? 38 : 45;
		Canvas.SetPos(LeftEdge+(267-IconW*0.65)*Unit,TopEdge+(TextY+4)*Unit);
		Canvas.SetDrawColor(255,255,255,255);
		Canvas.DrawTile(Sheet,IconW*1.3*Unit,H*1.3*Unit,
			X*Sheet.SizeX/884,Y*Sheet.SizeY/488,IconW*Sheet.SizeX/884,H*Sheet.SizeY/488);
		Label(Title,350,TextY+2,789,28,Ink);
		Paragraph(Body,350,TextY+32,789,40,20,Bright);
		++Row;
	}
}

function Render(int Section)
{
	BeginView();
	Page = Section;
	Row = 0;
	if(Page==0)
	{
		Picture(Sheet,126,84,884*1.26,488*1.23);
		Header("THE BASE",43,42);
		Header("TERMINALS",43,341);
		Header("COMMAND & CONQUER",328,34,19);
		Header("Protect your base and destroy the opposing base.",328,55,11);
		Header("THE TEAMS",328,83);
		Header("VETERANCY POINTS",328,201,12);
		Label("RECRUIT",555,363,62,13,Ink,1);
		Label("VETERAN",620,363,68,13,Ink,1);
		Label("ELITE",692,363,62,13,Ink,1);
		Label("HEROIC",757,363,62,13,Ink,1);
		Paragraph("Gain points to unlock rank bonuses for the rest of the match.",550,379,267,33,14,Bright);
		Header("SPECIAL CHARACTERS",328,292);
		Header("ECONOMY",613,42);
		Header("SPECIAL ITEMS",613,201);
	}
	else
		Panel(189,130,988,522);

	Item(1,68,"BARRACKS / HAND OF NOD","Unlocks advanced infantry classes for your team.",true);
	Item(1,117,"FACTORY / AIRSTRIP","Produces your team's vehicles.",true);
	Item(1,166,"REFINERY","Turns harvested Tiberium into team income.",true);
	Item(1,215,"POWER PLANT","Powers base defences and improves production.",true);
	Item(1,264,"BASE DEFENCES","Help keep your team's base safe.",true);
	Item(1,365,"PURCHASE TERMINAL","Interact to spend credits on vehicles, characters and equipment.");
	Item(1,414,"MASTER CONTROL TERMINAL","Displays a building's condition. Repair it to restore the building.");

	Item(2,103,"BROTHERHOOD OF NOD","The Brotherhood follows its enigmatic leader, Kane.");
	Item(2,146,"GLOBAL DEFENSE INITIATIVE","GDI brings together the resources of the world's most powerful nations.");
	if(Page==2)
	{
		Label("RECRUIT   /   VETERAN   /   ELITE   /   HEROIC",350,291,789,27,Ink);
		Label("Earn veterancy points to unlock bonuses for the rest of the match.",350,320,790,22,Bright);
		++Row;
	}
	Item(2,316,"ENGINEER","A support class that can restore friendly vehicles, infantry and buildings.");
	Item(2,365,"TECHNICIAN / HOTWIRE","Advanced support specialists with stronger repair abilities.");
	Item(2,414,"STEALTH BLACK HAND","A Nod specialist with a personal cloaking field.");

	Item(3,68,"EARNING CREDITS","A working refinery and harvester supply the whole team.");
	Item(3,117,"TEAM INCOME","Capture Tiberium silos and repair friendly units and structures to earn more.");
	Item(3,218,"AIRSTRIKE","A special support ability available through the purchase menu.");
	Item(3,267,"REPAIR TOOL","Restores allied units and buildings and helps your team capture silos.");
	Item(3,316,"C4","A demolition item carried by several character classes.");
	Item(3,365,"SUPERWEAPON BEACONS","High-cost special items available under the server's match rules.");
	Item(3,414,"PROXIMITY MINES","The mine limit shown on your HUD is shared by your entire team.");
}

defaultproperties
{
	Sheet=Texture2D'RenXPauseMenu.RenXPauseMenu_I2C4'
}
