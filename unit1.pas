unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, Math;

type

  TForm1 = class(TForm)
    InputButton: TButton;
    ClearButton: TButton;
    SaveButton: TButton;
    HeaderListBox: TListBox;
    OpenDialog1: TOpenDialog;
    SaveDialog1: TSaveDialog;
    ORFPosButton: TButton;
    ORFNegButton: TButton;
    GroupBox1: TGroupBox;
    GroupBox2: TGroupBox;
    InputListBox: TListBox;
    OutputListBox: TListBox;
    procedure GroupBox1Click(Sender: TObject);
    procedure InputListBoxClick(Sender: TObject);
    procedure InputButtonClick(Sender: TObject);
    procedure ClearButtonClick(Sender: TObject);
    procedure SaveButtonClick(Sender: TObject);
    procedure ORFPosButtonClick(Sender: TObject);
    procedure ORFNegButtonClick(Sender: TObject);
  private
    FSequence   : string;
    FTotalA, FTotalT, FTotalC, FTotalG : Integer;

    procedure LoadSequence(const AFilename: string);
    procedure ComputeStats;
    procedure DisplayStats;
    function  ReverseComplement(const ASeq: string): string;
    procedure FindORFs(const AStrand: string; IsNegative: Boolean);
    procedure AddWrapped(const APrefix, ASeq: string);
  public

  end;

const
  StartCodon = 'ATG';
  StopCodons : array[0..2] of string = ('TAA', 'TAG', 'TGA');

var
  Form1: TForm1;

implementation

{$R *.lfm}

function IsStopCodon(const ACodon: string): Boolean;
var
  I : Integer;
begin
  Result := False;
  for I := 0 to High(StopCodons) do
    if ACodon = StopCodons[I] then
    begin
      Result := True;
      Break;
    end;
end;

procedure TForm1.LoadSequence(const AFilename: string);
var
  SL   : TStringList;
  I    : Integer;
  Line : string;
begin
  FSequence := '';
  InputListBox.Clear;
  HeaderListBox.Clear;

  SL := TStringList.Create;
  try
    SL.LoadFromFile(AFilename);
    for I := 0 to SL.Count - 1 do
    begin
      Line := Trim(StringReplace(SL[I], #13, '', [rfReplaceAll]));
      if Line = '' then Continue;

      if (Length(Line) > 0) and (Line[1] = '>') then
      begin
        HeaderListBox.Items.Add(Line);
        Continue;
      end;

      if Line[1] = ';' then Continue;

      FSequence := FSequence + UpperCase(Line);
      InputListBox.Items.Add(UpperCase(Line));
    end;
  finally
    SL.Free;
  end;
end;

procedure TForm1.ComputeStats;
var
  I  : Integer;
  Ch : Char;
begin
  FTotalA := 0; FTotalT := 0; FTotalC := 0; FTotalG := 0;
  for I := 1 to Length(FSequence) do
  begin
    Ch := FSequence[I];
    case Ch of
      'A': Inc(FTotalA);
      'T': Inc(FTotalT);
      'C': Inc(FTotalC);
      'G': Inc(FTotalG);
    end;
  end;
end;

procedure TForm1.DisplayStats;
var
  Total                       : Integer;
  FreqA, FreqT, FreqC, FreqG : Double;
begin
  Total := FTotalA + FTotalT + FTotalC + FTotalG;
  if Total > 0 then
  begin
    FreqA := FTotalA / Total;
    FreqT := FTotalT / Total;
    FreqC := FTotalC / Total;
    FreqG := FTotalG / Total;
  end
  else
  begin
    FreqA := 0; FreqT := 0; FreqC := 0; FreqG := 0;
  end;

  OutputListBox.Items.Add('=== Sequence Statistics ===');
  OutputListBox.Items.Add('Total Base Pairs : ' + IntToStr(Total));
  OutputListBox.Items.Add('total A : ' + IntToStr(FTotalA));
  OutputListBox.Items.Add('total T : ' + IntToStr(FTotalT));
  OutputListBox.Items.Add('total C : ' + IntToStr(FTotalC));
  OutputListBox.Items.Add('total G : ' + IntToStr(FTotalG));
  OutputListBox.Items.Add('freq A  : ' + FloatToStr(FreqA));
  OutputListBox.Items.Add('freq T  : ' + FloatToStr(FreqT));
  OutputListBox.Items.Add('freq C  : ' + FloatToStr(FreqC));
  OutputListBox.Items.Add('freq G  : ' + FloatToStr(FreqG));
  OutputListBox.Items.Add('accl freq : ' + FloatToStr(FreqA+FreqT+FreqC+FreqG));
  OutputListBox.Items.Add('');
end;

function TForm1.ReverseComplement(const ASeq: string): string;
var
  I  : Integer;
  Ch : Char;
begin
  Result := '';
  for I := Length(ASeq) downto 1 do
  begin
    Ch := ASeq[I];
    case Ch of
      'A': Result := Result + 'T';
      'T': Result := Result + 'A';
      'C': Result := Result + 'G';
      'G': Result := Result + 'C';
    else
      Result := Result + Ch;
    end;
  end;
end;

procedure TForm1.AddWrapped(const APrefix, ASeq: string);
var
  WrapPos : Integer;
begin
  if Length(ASeq) <= 50 then
    OutputListBox.Items.Add(APrefix + ASeq)
  else
  begin
    OutputListBox.Items.Add(APrefix);
    WrapPos := 1;
    while WrapPos <= Length(ASeq) do
    begin
      OutputListBox.Items.Add('  ' + Copy(ASeq, WrapPos, 50));
      Inc(WrapPos, 50);
    end;
  end;
end;

procedure TForm1.FindORFs(const AStrand: string; IsNegative: Boolean);
var
  SeqLen        : Integer;
  I             : Integer;
  ORFStart      : Integer;
  ORFSeq        : string;
  ORFCount      : Integer;
  FrameORFCount : array[0..2] of Integer;
  Frame         : Integer;
  FrameOffset   : Integer;
  FrameLabel    : string;
  StartPos, StopPos : Integer;
  InORF         : Boolean;
  Codon         : string;
begin
  SeqLen := Length(AStrand);
  ORFCount := 0;
  FrameORFCount[0] := 0;
  FrameORFCount[1] := 0;
  FrameORFCount[2] := 0;

  for Frame := 0 to 2 do
  begin
    if IsNegative then
      FrameLabel := '-' + IntToStr(Frame + 1)
    else
      if Frame = 0 then FrameLabel := '+0'
      else FrameLabel := '+' + IntToStr(Frame);

    FrameOffset := Frame;
    I := 1 + FrameOffset;
    InORF := False;
    ORFStart := 0;
    ORFSeq := '';

    while I + 2 <= SeqLen do
    begin
      Codon := Copy(AStrand, I, 3);

      if not InORF then
      begin
        if Codon = StartCodon then
        begin
          InORF   := True;
          ORFStart := I;
          ORFSeq   := Codon;
        end;
      end
      else
      begin
        ORFSeq := ORFSeq + Codon;

        if IsStopCodon(Codon) then
        begin
          Inc(ORFCount);
          Inc(FrameORFCount[Frame]);

          if IsNegative then
          begin
            StartPos := SeqLen - ORFStart + 1;
            StopPos  := SeqLen - (ORFStart + Length(ORFSeq) - 1) + 1;
          end
          else
          begin
            StartPos := ORFStart;
            StopPos  := ORFStart + Length(ORFSeq) - 1;
          end;

          OutputListBox.Items.Add(
            Format('[Frame: %s][Start: %d  Stop: %d][Length: %d]',
              [FrameLabel, StartPos, StopPos, Length(ORFSeq)])
          );
          AddWrapped('ORF[' + IntToStr(ORFCount) + ']: ', ORFSeq);
          OutputListBox.Items.Add('');

          InORF  := False;
          ORFSeq := '';
        end;
      end;

      Inc(I, 3);
    end;

    OutputListBox.Items.Add(
      '--- [Frame ' + FrameLabel + '] ORFs found: ' +
      IntToStr(FrameORFCount[Frame]) + ' ---'
    );
    OutputListBox.Items.Add('');
  end;

  OutputListBox.Items.Insert(
    OutputListBox.Items.IndexOf('') + 1,
    'ORFs Found (total): ' + IntToStr(ORFCount)
  );
end;

procedure TForm1.InputButtonClick(Sender: TObject);
begin
  OpenDialog1.Filter :=
    'FASTA files (*.fasta;*.fa;*.txt)|*.fasta;*.fa;*.txt|All files (*.*)|*.*';
  OpenDialog1.Title := 'Open Sequence File';
  if OpenDialog1.Execute then
  begin
    LoadSequence(OpenDialog1.FileName);
    ComputeStats;
  end;
end;

procedure TForm1.ClearButtonClick(Sender: TObject);
begin
  OutputListBox.Clear;
  InputListBox.Clear;
  HeaderListBox.Clear;
  FSequence := '';
  FTotalA := 0; FTotalT := 0; FTotalC := 0; FTotalG := 0;
end;

procedure TForm1.SaveButtonClick(Sender: TObject);
begin
  if OutputListBox.Items.Count = 0 then
  begin
    ShowMessage('Nothing to save — run an ORF scan first.');
    Exit;
  end;
  SaveDialog1.Filter := 'Text files (*.txt)|*.txt|All files (*.*)|*.*';
  SaveDialog1.Title := 'Save ORF Results';
  SaveDialog1.DefaultExt := 'txt';
  if SaveDialog1.Execute then
    OutputListBox.Items.SaveToFile(SaveDialog1.FileName);
end;

procedure TForm1.ORFPosButtonClick(Sender: TObject);
begin
  if FSequence = '' then
  begin
    ShowMessage('Please load a sequence file first.');
    Exit;
  end;
  OutputListBox.Clear;
  DisplayStats;
  FindORFs(FSequence, False);
end;

procedure TForm1.ORFNegButtonClick(Sender: TObject);
var
  RevComp : string;
begin
  if FSequence = '' then
  begin
    ShowMessage('Please load a sequence file first.');
    Exit;
  end;
  OutputListBox.Clear;
  DisplayStats;
  RevComp := ReverseComplement(FSequence);
  FindORFs(RevComp, True);
end;

procedure TForm1.InputListBoxClick(Sender: TObject);
begin
end;

procedure TForm1.GroupBox1Click(Sender: TObject);
begin
end;

end.
