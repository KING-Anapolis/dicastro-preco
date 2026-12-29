unit uConexao;

{ Estabilidade da conexão com o Firebird.

  - Trata todas as exceções não capturadas (grava no log e troca a caixa
    padrão do Lazarus por um aviso em português).
  - Quando a conexão cai, reconecta sozinho e pede à tela principal que
    reabra as consultas.

  Somente a conexão é refeita: gravações nunca são repetidas automaticamente. }

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

type
  TEventoConexao = procedure of object;
  TEventoEstadoConexao = procedure(const AAviso: String) of object;

  { Tconexao }

  Tconexao = class
  private
    FAgendada: Boolean;
    FRecuperando: Boolean;
    FExibindoErro: Boolean;
    FUltimoErro: String;
    FUltimoErroEm: QWord;
    procedure TratarExcecao(Sender: TObject; E: Exception);
    procedure RecuperarAgendado(Dados: PtrInt);
    procedure Sinalizar(const AAviso: String);
    function TentarReconectar: Boolean;
    procedure DepoisDeReconectar;
  public
    { Reabre as consultas da tela. }
    AoReconectar: TEventoConexao;
    { Aviso para a tela; texto vazio = conexão normal. }
    AoMudarEstado: TEventoEstadoConexao;
    procedure Instalar;
    { Testa a conexão com uma consulta mínima no servidor. }
    function Ativa: Boolean;
    { Várias tentativas e, se falhar, pergunta ao usuário. }
    procedure Recuperar;
    { Uma tentativa, sem caixas de diálogo (atualização automática). }
    function ReconectarSilencioso: Boolean;
    { Chamar antes de uma ação do usuário que depende do banco. }
    function Garantir: Boolean;
    property Recuperando: Boolean read FRecuperando;
  end;

function EhConexaoPerdida(E: Exception): Boolean;

var
  Conexao: Tconexao;

implementation

uses
  Classes, Forms, Controls, Dialogs, DB, ZDataset, ZAbstractRODataset,
  uDm, uFuncoes;

const
  TENTATIVAS = 3;
  PAUSA_MS = 1500;
  AVISO_RECONECTANDO = 'Conexão com o servidor perdida. Reconectando...';
  AVISO_SEM_CONEXAO = 'Sem conexão com o servidor. Nova tentativa automática em instantes.';

{ Log nunca pode derrubar o tratamento de erro. }
procedure Registrar(const AMensagem, ATipo: String);
begin
  try
    GravaLog(AMensagem, ATipo);
  except
  end;
end;

function EhConexaoPerdida(E: Exception): Boolean;
var
  Codigo: Integer;
begin
  Result := E is EZDatabaseConnectionLostError;
  if Result then Exit;
  { códigos GDS de falha de rede / conexão encerrada pelo servidor }
  for Codigo := 335544721 to 335544727 do
    if Pos(IntToStr(Codigo), E.Message) > 0 then Exit(True);
  Result := (Pos('335544741', E.Message) > 0) or  { lost db connection }
            (Pos('335544856', E.Message) > 0);    { attachment shutdown }
end;

{ Tconexao }

procedure Tconexao.Instalar;
begin
  Application.OnException := @TratarExcecao;
end;

{ Não usa zCon.Ping: na Zeos 8 com Firebird ele responde "ok" mesmo com a
  conexão morta. }
function Tconexao.Ativa: Boolean;
var
  Consulta: TZQuery;
begin
  Result := False;
  if not Assigned(data) or not data.zCon.Connected then Exit;
  try
    Consulta := TZQuery.Create(nil);
    try
      Consulta.Connection := data.zCon;
      Consulta.SQL.Text := 'select 1 from rdb$database';
      Consulta.Open;
      Result := True;
    finally
      Consulta.Free;
    end;
  except
    on E: Exception do
      Registrar('Teste de conexão falhou: ' + E.Message, 'AVISO');
  end;
end;

procedure Tconexao.Sinalizar(const AAviso: String);
begin
  if Assigned(AoMudarEstado) then
    AoMudarEstado(AAviso);
end;

function Tconexao.TentarReconectar: Boolean;
begin
  try
    data.zCon.Disconnect;
  except
    { a conexão antiga já está morta }
  end;
  Result := data.ConectaDB and Ativa;
end;

procedure Tconexao.DepoisDeReconectar;
begin
  Registrar('Conexão com o banco restabelecida', 'INFO');
  data.LiberarBloqueiosPendentes;
  Sinalizar('');
  if Assigned(AoReconectar) then
    try
      AoReconectar();
    except
      on E: Exception do
        Registrar('Falha ao reabrir as consultas: ' + E.Message, 'ERRO');
    end;
end;

procedure Tconexao.Recuperar;
var
  Tentativa: Integer;
  Conectou: Boolean;
  Resposta: TModalResult;
begin
  if FRecuperando then Exit;
  FRecuperando := True;
  try
    repeat
      Sinalizar(AVISO_RECONECTANDO);
      Conectou := False;
      Screen.Cursor := crHourGlass;
      try
        for Tentativa := 1 to TENTATIVAS do
        begin
          Conectou := TentarReconectar;
          if Conectou then Break;
          if Tentativa < TENTATIVAS then Sleep(PAUSA_MS);
        end;
      finally
        Screen.Cursor := crDefault;
      end;

      if Conectou then
      begin
        DepoisDeReconectar;
        Exit;
      end;

      Sinalizar(AVISO_SEM_CONEXAO);
      Resposta := QuestionDlg('Sem conexão',
        'Não foi possível falar com o servidor do banco de dados.' +
        LineEnding + LineEnding +
        'Verifique a rede e se o servidor está ligado.',
        mtWarning,
        [mrRetry, 'Tentar novamente', 'IsDefault', mrClose, 'Fechar o programa'],
        0);

      if Resposta = mrClose then
        Application.Terminate;
    until Resposta <> mrRetry;
  finally
    FRecuperando := False;
  end;
end;

function Tconexao.ReconectarSilencioso: Boolean;
begin
  Result := False;
  if FRecuperando then Exit;
  FRecuperando := True;
  try
    Sinalizar(AVISO_RECONECTANDO);
    Result := TentarReconectar;
    if Result then
      DepoisDeReconectar
    else
      Sinalizar(AVISO_SEM_CONEXAO);
  finally
    FRecuperando := False;
  end;
end;

function Tconexao.Garantir: Boolean;
begin
  if FRecuperando then Exit(False);
  if Ativa then Exit(True);
  Recuperar;
  Result := Ativa;
end;

procedure Tconexao.RecuperarAgendado(Dados: PtrInt);
begin
  FAgendada := False;
  Recuperar;
end;

procedure Tconexao.TratarExcecao(Sender: TObject; E: Exception);
var
  Mensagem: String;
  ErroDeBanco: Boolean;
begin
  if E is EAbort then Exit;
  Mensagem := E.ClassName + ': ' + E.Message;
  Registrar('Exceção não tratada - ' + Mensagem, 'ERRO');

  { durante a recuperação os erros em cascata ficam só no log }
  if FRecuperando or FAgendada then Exit;

  ErroDeBanco := (E is EDatabaseError) or (Pos('EZ', E.ClassName) = 1);
  if EhConexaoPerdida(E) or (ErroDeBanco and not Ativa) then
  begin
    { reconecta fora da pilha que falhou (pintura de grade, evento de dataset) }
    FAgendada := True;
    Application.QueueAsyncCall(@RecuperarAgendado, 0);
    Exit;
  end;

  { o mesmo erro repetido em sequência não empilha caixas }
  if FExibindoErro or
     ((Mensagem = FUltimoErro) and (GetTickCount64 - FUltimoErroEm < 5000)) then
    Exit;

  FExibindoErro := True;
  try
    MessageDlg('Atenção',
      'Não foi possível concluir a operação.' + LineEnding + LineEnding +
      E.Message + LineEnding + LineEnding +
      'O detalhe foi gravado na pasta Logs.',
      mtError, [mbOK], 0);
  finally
    FExibindoErro := False;
    FUltimoErro := Mensagem;
    FUltimoErroEm := GetTickCount64;
  end;
end;

initialization
  Conexao := Tconexao.Create;

finalization
  FreeAndNil(Conexao);

end.
