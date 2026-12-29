program conexao_smoke;

{ Derruba a propria sessao no Firebird e confere a recuperacao.
  Para compilar, copie ..\udm.lfm para esta pasta (apague depois).
  Para rodar, precisa de Conf.INI e fbclient.dll na pasta do executavel. }

{$mode objfpc}{$H+}
{$apptype console}

uses
  Interfaces, Classes, SysUtils, Forms, ZDataset, ZConnection,
  uDm, uVar, uConexao;

type
  TOuvinte = class
    Reaberturas: Integer;
    procedure Reabrir;
  end;

procedure TOuvinte.Reabrir;
begin
  Inc(Reaberturas);
  data.qryProdutos.Open;
end;

procedure Conferir(ACondicao: Boolean; const ATexto: String);
begin
  if ACondicao then WriteLn('OK    ', ATexto)
  else
  begin
    WriteLn('FALHA ', ATexto);
    ExitCode := 1;
  end;
end;

procedure DerrubarSessao;
var
  Outra: TZConnection;
  Q: TZQuery;
  ID: Int64;
begin
  Q := TZQuery.Create(nil);
  Outra := TZConnection.Create(nil);
  try
    Q.Connection := data.zCon;
    Q.SQL.Text := 'select current_connection from rdb$database';
    Q.Open;
    ID := Q.Fields[0].AsLargeInt;
    Q.Close;
    Outra.Protocol := data.zCon.Protocol;
    Outra.LibraryLocation := data.zCon.LibraryLocation;
    Outra.HostName := data.zCon.HostName;
    Outra.Port := data.zCon.Port;
    Outra.Database := data.zCon.Database;
    Outra.User := data.zCon.User;
    Outra.Password := data.zCon.Password;
    Outra.Properties.Assign(data.zCon.Properties);
    Outra.Connect;
    Outra.ExecuteDirect('delete from mon$attachments where mon$attachment_id = ' +
      IntToStr(ID));
  finally
    Outra.Free;
    Q.Free;
  end;
  Sleep(1500);
end;

procedure AbrirProdutos;
begin
  data.qryProdutos.Close;
  data.qryProdutos.ParamByName('STATUS').AsString := 'A';
  data.qryProdutos.Open;
end;

var
  Ouvinte: TOuvinte;
  T: QWord;
  Linhas: Integer;
  Perdida: Boolean;
  HostBom: String;
  Grande: TZQuery;
begin
  Application.Initialize;
  Application.CreateForm(Tdata, data);
  CarregaVariaveis;
  Conexao.Instalar;
  Ouvinte := TOuvinte.Create;
  Conferir(data.ConectaDB, 'conecta');

  T := GetTickCount64;
  AbrirProdutos;
  WriteLn('      abrir produtos: ', GetTickCount64 - T, ' ms');

  WriteLn('      produtos na base: ', data.qryProdutos.RecordCount);

  { cenario da imagem: consulta grande ainda sendo lida quando a conexao cai }
  Grande := TZQuery.Create(nil);
  Grande.Connection := data.zCon;
  Grande.SQL.Text := 'select first 200000 a.rdb$field_name, b.rdb$field_name ' +
    'from rdb$fields a cross join rdb$fields b';
  Grande.Open;
  DerrubarSessao;
  Perdida := False;
  Conexao.AoReconectar := @Ouvinte.Reabrir;
  try
    Grande.Last;
  except
    on E: Exception do
    begin
      WriteLn('      ', E.ClassName, ': ', E.Message);
      Perdida := EhConexaoPerdida(E);
      Application.HandleException(nil);
    end;
  end;
  Conferir(Perdida, 'queda reconhecida durante a leitura');
  Application.ProcessMessages;
  Conferir(Conexao.Ativa, 'reconectou pelo tratamento global');
  Conferir((Ouvinte.Reaberturas = 1) and data.qryProdutos.Active, 'consulta reaberta');
  Grande.Free;

  { com a lista carregada inteira a rolagem nao depende do servidor }
  AbrirProdutos;
  T := GetTickCount64;
  data.qryProdutos.FetchAll;
  Linhas := data.qryProdutos.RecordCount;
  WriteLn('      carregar tudo: ', GetTickCount64 - T, ' ms, ', Linhas, ' linhas');
  DerrubarSessao;
  Perdida := False;
  try
    data.qryProdutos.Last;
    data.qryProdutos.First;
  except
    Perdida := True;
  end;
  Conferir(not Perdida, 'rolagem sem servidor apos carregar tudo');
  Conferir(not Conexao.Ativa, 'teste de conexao detecta a queda');
  Conferir(Conexao.ReconectarSilencioso, 'reconexao silenciosa');

  { servidor inacessivel: falha sem travar e guarda o bloqueio }
  HostBom := Variaveis.HostDB;
  Variaveis.HostDB := '127.0.0.1/1';
  T := GetTickCount64;
  Conferir(not Conexao.ReconectarSilencioso, 'servidor fora retorna falha');
  WriteLn('      tempo da falha: ', GetTickCount64 - T, ' ms');
  data.LiberarUsoProduto(-999999);
  Variaveis.HostDB := HostBom;
  Conferir(Conexao.ReconectarSilencioso, 'volta quando o servidor volta');

  Ouvinte.Free;
end.
