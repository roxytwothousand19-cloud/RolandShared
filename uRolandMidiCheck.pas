unit uRolandMidiCheck;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ De regels van een MIDI-controlescherm: per instelling wat er nu staat, hoe je het oplost en of het
  klopt. Alleen gegevens (geen scherm en geen MIDI), zodat de code die de regels maakt met gewone FPC te
  testen is. controls\uRolandMidiView tekent ze. }

interface

type
  { Een regel: de instelling, wat er nu staat, hoe je het oplost ('|' = regeleinde, alleen getoond als Ok
    False is), of het klopt en of een klik op de regel iets doet. }
  TMidiCheck = record
    Caption: string;
    Detail: string;
    Fix: string;
    Ok: Boolean;
    Clickable: Boolean;
  end;
  TMidiChecks = array of TMidiCheck;

{ True als er regels zijn en ze allemaal kloppen. }
function MidiChecksAllOk(const AChecks: TMidiChecks): Boolean;
{ Dezelfde regels met dezelfde uitslag? (Om niet onnodig opnieuw te tekenen.) }
function MidiChecksEqual(const A, B: TMidiChecks): Boolean;

implementation

function MidiChecksAllOk(const AChecks: TMidiChecks): Boolean;
var
  lI: Integer;
begin
  Result := Length(AChecks) > 0;
  for lI := 0 to High(AChecks) do
    if not AChecks[lI].Ok then
      Result := False;
end;

function MidiChecksEqual(const A, B: TMidiChecks): Boolean;
var
  lI: Integer;
begin
  Result := Length(A) = Length(B);
  if not Result then Exit;
  for lI := 0 to High(A) do
    if (A[lI].Caption <> B[lI].Caption) or (A[lI].Detail <> B[lI].Detail) or (A[lI].Fix <> B[lI].Fix) or
       (A[lI].Ok <> B[lI].Ok) or (A[lI].Clickable <> B[lI].Clickable) then
      Exit(False);
end;

end.
