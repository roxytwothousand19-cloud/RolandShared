unit uVsrStrip;

{$mode objfpc}{$H+}

{ Een mixerstrip in de stijl van de strips van de VSR-recorder, voor elke mixer-editor:

    titelknop (kanaalnummer, kiest het kanaal) - keuzebox (de ingang) - twee send-knoppen met een
    schakelaar eronder - busknoppen (12 34 56 78) - EQ-knop - pan - waarde - fader - M, S, R en L.

  Wat erop staat kies je met Parts; wat er ondereen komt volgt vanzelf (de fader krijgt de ruimte die
  overblijft, zoals bij de VSR). De strip kent geen mixer en geen MIDI: de besturingen zijn gewone
  TVsrKnob, TVsrFader, TVsrButton en TVsrChoice die je via de properties (Fader, PanKnob,
  BusButtons[i], ...) aan je eigen gegevens koppelt. LevelText is de tekst in het vakje boven de fader.

  Gebruik:
    lStrip := TVsrStrip.Create(Self);
    lStrip.Parent := ...;  lStrip.SetBounds(...);
    lStrip.Parts := [spInput, spSends, spBuses, spEq, spPan, spFader, spMute, spLink];
    lStrip.Caption := '1';
    lStrip.SetBuses(['12', '34', '56', '78']);
    lStrip.Fader.SetRange(0, 127, 100);  lStrip.Fader.OnChange := ...; }

interface

uses
  Classes, SysUtils, Math, Controls, Graphics, LCLType, BGRABitmap, BGRABitmapTypes,
  uVsrTheme, uVsrControl, uVsrKnob, uVsrFader, uVsrButton, uVsrChoice;

const
  VSR_STRIP_MAX_BUSES = 8;

type
  TVsrStripPart = (spInput, spSends, spSendSwitch, spBuses, spEq, spPan, spFader, spMute, spSolo, spRec,
    spLink);
  TVsrStripParts = set of TVsrStripPart;

  TVsrStrip = class(TVsrControl)
  private
    FParts: TVsrStripParts;
    FTitleButton: TVsrButton;
    FInput: TVsrChoice;
    FSend: array[1..2] of TVsrKnob;
    FSendSw: array[1..2] of TVsrButton;
    FSendCaption: array[1..2] of string;
    FBuses: array[0..VSR_STRIP_MAX_BUSES - 1] of TVsrButton;
    FBusCount: Integer;
    FBusColumns: Integer;
    FEq: TVsrButton;
    FPan: TVsrKnob;
    FFader: TVsrFader;
    FMute, FSolo, FRec, FLink: TVsrButton;
    FLevelText: string;
    FLevelRect: TRect;
    FSendLabelY: Integer;
    FLayouting: Boolean;
    function NewButton(const ACaption: string; AKind: TVsrButtonKind; ASize: Integer): TVsrButton;
    procedure SetParts(AValue: TVsrStripParts);
    procedure SetLevelText(const AValue: string);
    function GetBus(AIndex: Integer): TVsrButton;
    function GetSendKnob(AIndex: Integer): TVsrKnob;
    function GetSendSwitch(AIndex: Integer): TVsrButton;
    function GetSendCaption(AIndex: Integer): string;
    procedure SetSendCaption(AIndex: Integer; const AValue: string);
    procedure SetBusColumns(AValue: Integer);
    function GetCaption: TCaption;
    procedure SetCaptionText(const AValue: TCaption);
  protected
    procedure Paint; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Relayout;
    { De busknoppen: een per opschrift (hoogstens 8). }
    procedure SetBuses(const ACaptions: array of string);
    property Parts: TVsrStripParts read FParts write SetParts;
    property TitleButton: TVsrButton read FTitleButton;
    property InputChoice: TVsrChoice read FInput;
    property SendKnob[AIndex: Integer]: TVsrKnob read GetSendKnob;           // 1 en 2
    property SendSwitch[AIndex: Integer]: TVsrButton read GetSendSwitch;     // 1 en 2
    property SendCaption[AIndex: Integer]: string read GetSendCaption write SetSendCaption;
    property Bus[AIndex: Integer]: TVsrButton read GetBus;
    property BusCount: Integer read FBusCount;
    property BusColumns: Integer read FBusColumns write SetBusColumns;
    property EqButton: TVsrButton read FEq;
    property PanKnob: TVsrKnob read FPan;
    property Fader: TVsrFader read FFader;
    property MuteButton: TVsrButton read FMute;
    property SoloButton: TVsrButton read FSolo;
    property RecButton: TVsrButton read FRec;
    property LinkButton: TVsrButton read FLink;
    property LevelText: string read FLevelText write SetLevelText;
    property Caption: TCaption read GetCaption write SetCaptionText;
  end;

implementation

constructor TVsrStrip.Create(AOwner: TComponent);
var
  i: Integer;
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle - [csOpaque];
  Color := clVsrHeaderFill;
  FParts := [spInput, spSends, spSendSwitch, spBuses, spEq, spPan, spFader, spMute, spLink];
  FBusColumns := 2;
  FSendCaption[1] := 'F1';
  FSendCaption[2] := 'F2';
  SetBounds(0, 0, 48, 424);
  FTitleButton := NewButton('', vbTab, 11);
  FTitleButton.GroupIndex := 1;
  FInput := TVsrChoice.Create(Self);
  FInput.Parent := Self;
  FInput.FontSize := 9;
  for i := 1 to 2 do
  begin
    FSend[i] := TVsrKnob.Create(Self);
    FSend[i].Parent := Self;
    FSendSw[i] := NewButton('', vbAccent, 9);
    FSendSw[i].AutoToggle := False;
  end;
  for i := 0 to VSR_STRIP_MAX_BUSES - 1 do
  begin
    FBuses[i] := NewButton('', vbAccent, 9);
    FBuses[i].Visible := False;
    FBuses[i].AutoToggle := False;
  end;
  FEq := NewButton('EQ', vbAccent, 10);
  FPan := TVsrKnob.Create(Self);
  FPan.Parent := Self;
  FPan.Bipolar := True;
  FFader := TVsrFader.Create(Self);
  FFader.Parent := Self;
  FMute := NewButton('M', vbMute, 10);
  FSolo := NewButton('S', vbSolo, 10);
  FRec := NewButton('R', vbRec, 10);
  FLink := NewButton('L', vbAccent, 10);
  Relayout;
end;

function TVsrStrip.NewButton(const ACaption: string; AKind: TVsrButtonKind; ASize: Integer): TVsrButton;
begin
  Result := TVsrButton.Create(Self);
  Result.Parent := Self;
  Result.Caption := ACaption;
  Result.Kind := AKind;
  Result.FontSize := ASize;
end;

procedure TVsrStrip.SetBuses(const ACaptions: array of string);
var
  i: Integer;
begin
  FBusCount := Min(Length(ACaptions), VSR_STRIP_MAX_BUSES);
  for i := 0 to VSR_STRIP_MAX_BUSES - 1 do
    if i < FBusCount then FBuses[i].Caption := ACaptions[i];
  Relayout;
end;

procedure TVsrStrip.SetParts(AValue: TVsrStripParts);
begin
  if FParts = AValue then Exit;
  FParts := AValue;
  Relayout;
end;

procedure TVsrStrip.SetLevelText(const AValue: string);
begin
  if FLevelText = AValue then Exit;
  FLevelText := AValue;
  Invalidate;
end;

function TVsrStrip.GetBus(AIndex: Integer): TVsrButton;
begin
  Result := FBuses[EnsureRange(AIndex, 0, VSR_STRIP_MAX_BUSES - 1)];
end;

function TVsrStrip.GetSendKnob(AIndex: Integer): TVsrKnob;
begin
  Result := FSend[EnsureRange(AIndex, 1, 2)];
end;

function TVsrStrip.GetSendSwitch(AIndex: Integer): TVsrButton;
begin
  Result := FSendSw[EnsureRange(AIndex, 1, 2)];
end;

function TVsrStrip.GetSendCaption(AIndex: Integer): string;
begin
  Result := FSendCaption[EnsureRange(AIndex, 1, 2)];
end;

procedure TVsrStrip.SetSendCaption(AIndex: Integer; const AValue: string);
begin
  FSendCaption[EnsureRange(AIndex, 1, 2)] := AValue;
  Invalidate;
end;

procedure TVsrStrip.SetBusColumns(AValue: Integer);
begin
  FBusColumns := EnsureRange(AValue, 1, VSR_STRIP_MAX_BUSES);
  Relayout;
end;

function TVsrStrip.GetCaption: TCaption;
begin
  Result := FTitleButton.Caption;
end;

procedure TVsrStrip.SetCaptionText(const AValue: TCaption);
begin
  FTitleButton.Caption := AValue;
end;

procedure TVsrStrip.Resize;
begin
  inherited Resize;
  Relayout;
end;

{ Zet de besturingen onder elkaar; wat niet in Parts staat verdwijnt. De fader krijgt de rest van de hoogte. }
procedure TVsrStrip.Relayout;
const
  cPad = 2;
var
  lY, lW, lI, lRow, lCol, lBtnW, lKnob, lRows, lN, lBottom, lX: Integer;
  lButtons: array[0..3] of TVsrButton;
  lWanted: array[0..3] of Boolean;
begin
  if FLayouting or (FFader = nil) or (FLink = nil) then Exit;
  FLayouting := True;
  try
    lW := Width - 2 * cPad;
    lY := 3;
    FTitleButton.SetBounds(cPad, lY, lW, 18);
    Inc(lY, 21);

    FInput.Visible := spInput in FParts;
    if FInput.Visible then
    begin
      FInput.SetBounds(cPad, lY, lW, 18);
      Inc(lY, 22);
    end;

    for lI := 1 to 2 do
    begin
      FSend[lI].Visible := spSends in FParts;
      FSendSw[lI].Visible := (spSends in FParts) and (spSendSwitch in FParts);
    end;
    if spSends in FParts then
    begin
      lKnob := Min(20, lW div 2 - 2);
      FSend[1].SetBounds(cPad + (lW div 2 - lKnob) div 2, lY, lKnob, lKnob);
      FSend[2].SetBounds(cPad + lW div 2 + (lW div 2 - lKnob) div 2, lY, lKnob, lKnob);
      Inc(lY, lKnob);
      FSendLabelY := lY;
      Inc(lY, 14);
      if spSendSwitch in FParts then
      begin
        FSendSw[1].SetBounds(cPad, lY, lW div 2, 15);
        FSendSw[2].SetBounds(cPad + lW div 2, lY, lW div 2, 15);
        Inc(lY, 19);
      end;
    end;

    for lI := 0 to VSR_STRIP_MAX_BUSES - 1 do
      FBuses[lI].Visible := (spBuses in FParts) and (lI < FBusCount);
    if (spBuses in FParts) and (FBusCount > 0) then
    begin
      lBtnW := lW div FBusColumns;
      lRows := (FBusCount + FBusColumns - 1) div FBusColumns;
      for lI := 0 to FBusCount - 1 do
      begin
        lRow := lI div FBusColumns;
        lCol := lI mod FBusColumns;
        FBuses[lI].SetBounds(cPad + lCol * lBtnW, lY + lRow * 18, lBtnW, 16);
      end;
      Inc(lY, lRows * 18 + 2);
    end;

    FEq.Visible := spEq in FParts;
    if FEq.Visible then
    begin
      FEq.SetBounds(cPad, lY, lW, 18);
      Inc(lY, 22);
    end;

    FPan.Visible := spPan in FParts;
    if FPan.Visible then
    begin
      lKnob := Min(28, lW - 8);
      FPan.SetBounds(cPad + (lW - lKnob) div 2, lY, lKnob, lKnob);
      Inc(lY, lKnob + 4);
    end;

    // onderaan: M S R L in een rij
    lWanted[0] := spMute in FParts;
    lWanted[1] := spSolo in FParts;
    lWanted[2] := spRec in FParts;
    lWanted[3] := spLink in FParts;
    lButtons[0] := FMute; lButtons[1] := FSolo; lButtons[2] := FRec; lButtons[3] := FLink;
    lN := 0;
    for lI := 0 to 3 do
    begin
      lButtons[lI].Visible := lWanted[lI];
      if lWanted[lI] then Inc(lN);
    end;
    lBottom := Height - 4;
    if lN > 0 then
    begin
      lBtnW := lW div lN;
      lX := cPad;
      for lI := 0 to 3 do
        if lWanted[lI] then
        begin
          lButtons[lI].SetBounds(lX, Height - 24, lBtnW, 20);
          Inc(lX, lBtnW);
        end;
      lBottom := Height - 28;
    end;

    FFader.Visible := spFader in FParts;
    if FFader.Visible then
    begin
      FLevelRect := Rect(cPad, lY, cPad + lW, lY + 16);
      Inc(lY, 20);
      FFader.SetBounds(cPad + (lW - 28) div 2, lY, 28, Max(40, lBottom - lY));
    end
    else
      FLevelRect := Rect(0, 0, 0, 0);
  finally
    FLayouting := False;
  end;
  Invalidate;
end;

procedure TVsrStrip.Paint;
var
  lBmp: TBGRABitmap;
begin
  lBmp := BeginDraw;
  lBmp.FillRoundRectAntialias(0, 0, Width, Height, 3, 3, VsrBGRA(clVsrHeaderFill));
  lBmp.RoundRectAntialias(0.75, 0.75, Width - 0.75, Height - 0.75, 3, 3, VsrBGRA(clVsrInk), 1.5);
  if spFader in FParts then
    lBmp.FillRoundRectAntialias(FLevelRect.Left, FLevelRect.Top, FLevelRect.Right, FLevelRect.Bottom, 2, 2,
      VsrBGRA(clVsrInk));
  EndDraw;
  if spFader in FParts then
    PaintText(FLevelRect, FLevelText, clVsrAccent, 10, taCenter, True);
  if spSends in FParts then
  begin
    PaintText(Rect(0, FSendLabelY, Width div 2, FSendLabelY + 13), FSendCaption[1], clVsrTextDim, 9);
    PaintText(Rect(Width div 2, FSendLabelY, Width, FSendLabelY + 13), FSendCaption[2], clVsrTextDim, 9);
  end;
end;

end.
