unit uHash;

{ SHA-256 de arquivo pelo Windows (bcrypt.dll), sem DLL extra. }

{$mode ObjFPC}{$H+}
{$codepage utf8}

interface

{ Resumo em hexadecimal minúsculo; exceção quando não dá para calcular. }
function Sha256Arquivo(const AArquivo: String): String;

implementation

uses
  Classes, SysUtils;

const
  BCRYPT = 'bcrypt.dll';

function BCryptOpenAlgorithmProvider(out AAlg: Pointer; AId, AImpl: PWideChar;
  AFlags: LongWord): LongInt; stdcall; external BCRYPT;
function BCryptCloseAlgorithmProvider(AAlg: Pointer;
  AFlags: LongWord): LongInt; stdcall; external BCRYPT;
function BCryptCreateHash(AAlg: Pointer; out AHash: Pointer; AObj: Pointer;
  ATamObj: LongWord; ASegredo: Pointer; ATamSegredo,
  AFlags: LongWord): LongInt; stdcall; external BCRYPT;
function BCryptHashData(AHash, ADados: Pointer;
  ATam, AFlags: LongWord): LongInt; stdcall; external BCRYPT;
function BCryptFinishHash(AHash, ASaida: Pointer;
  ATam, AFlags: LongWord): LongInt; stdcall; external BCRYPT;
function BCryptDestroyHash(AHash: Pointer): LongInt; stdcall; external BCRYPT;

procedure Conferir(AStatus: LongInt);
begin
  if AStatus < 0 then
    raise Exception.Create('SHA-256 indisponível (0x' + HexStr(AStatus, 8) + ')');
end;

function Sha256Arquivo(const AArquivo: String): String;
var
  Alg, Hash: Pointer;
  Arq: TFileStream;
  Bloco: array of Byte;
  Resumo: array[0..31] of Byte;
  Lidos, I: Integer;
begin
  Result := '';
  Bloco := nil;
  SetLength(Bloco, 256 * 1024);
  Resumo[0] := 0;
  Arq := TFileStream.Create(AArquivo, fmOpenRead or fmShareDenyWrite);
  try
    Conferir(BCryptOpenAlgorithmProvider(Alg, 'SHA256', nil, 0));
    try
      Conferir(BCryptCreateHash(Alg, Hash, nil, 0, nil, 0, 0));
      try
        repeat
          Lidos := Arq.Read(Bloco[0], Length(Bloco));
          if Lidos > 0 then
            Conferir(BCryptHashData(Hash, @Bloco[0], Lidos, 0));
        until Lidos <= 0;
        Conferir(BCryptFinishHash(Hash, @Resumo[0], SizeOf(Resumo), 0));
      finally
        BCryptDestroyHash(Hash);
      end;
    finally
      BCryptCloseAlgorithmProvider(Alg, 0);
    end;
  finally
    Arq.Free;
  end;
  for I := 0 to High(Resumo) do
    Result := Result + LowerCase(HexStr(Resumo[I], 2));
end;

end.
