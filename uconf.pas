unit uConf;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls,
  Spin, ColorSpeedButton, LCLIntf, uFuncoes, uTema, uLembrarLogin,
  uTipoProduto, uJanela;

type

  { TfrmConf }

  TfrmConf = class(TForm)
    ckInativos: TCheckBox;
    Label1: TLabel;
    Label12: TLabel;
    Label13: TLabel;
    Label2: TLabel;
    Panel1: TPanel;
    Panel2: TPanel;
    Panel3: TPanel;
    SpinEdit1: TSpinEdit;
    SpinEdit2: TSpinEdit;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure Label2Click(Sender: TObject);
    procedure Panel3Click(Sender: TObject);
  private
    FBtnSalvar: TColorSpeedButton;
    FBtnEsquecer: TColorSpeedButton;
    FTipos: array[Low(TIPOS_PRODUTO)..High(TIPOS_PRODUTO)] of TCheckBox;
    procedure Salvar;
    procedure CriarTipos;
    procedure MarcarTodosClick(Sender: TObject);
    procedure Modernizar;
    procedure AtualizarBotaoEsquecer;
    procedure EsquecerClick(Sender: TObject);

  public

  end;

var
  frmConf: TfrmConf;

implementation

{$R *.lfm}

{ TfrmConf }

procedure TfrmConf.Panel3Click(Sender: TObject);
begin
  Salvar;
end;

procedure TfrmConf.Salvar;
var
  Tipos: String;
  I: Integer;
begin
  Tipos := '';
  for I := Low(FTipos) to High(FTipos) do
    if FTipos[I].Checked then
    begin
      if Tipos <> '' then Tipos := Tipos + ',';
      Tipos := Tipos + TIPOS_PRODUTO[I].Codigo;
    end;
  if Tipos = '' then
  begin
    MessageDlg('Tipo de produto', 'Marque pelo menos um tipo de produto.',
      mtWarning, [mbOK], 0);
    Exit;
  end;

  PGravaINI('DICASTRO', 'TAM_FONTE', IntToStr(SpinEdit1.Value));
  PGravaINI('DICASTRO', 'HIS_LINHAS', IntToStr(SpinEdit2.Value));
  PGravaINI('DICASTRO', 'MOSTRAR_INATIVOS', IntToStr(Ord(ckInativos.Checked)));
  GravarTiposEscolhidos(Tipos);
  Close;
end;

{ Uma caixa por tipo, em duas colunas, entre os inativos e os botões. }
procedure TfrmConf.CriarTipos;
var
  I, Linhas: Integer;
begin
  if FTipos[0] <> nil then Exit;
  NovoRotulo(Self, Panel1, 'Tipo de Produto', 8, 176).Font.Style := [fsBold];
  Linhas := (Length(FTipos) + 1) div 2;
  for I := Low(FTipos) to High(FTipos) do
  begin
    FTipos[I] := TCheckBox.Create(Self);
    FTipos[I].Name := 'ckTipo' + IntToStr(I);
    FTipos[I].Parent := Panel1;
    FTipos[I].AutoSize := False;
    FTipos[I].Caption := TIPOS_PRODUTO[I].Nome;
    FTipos[I].SetBounds(Escala(8 + 152 * (I div Linhas)),
      Escala(200 + 26 * (I mod Linhas)), Escala(145), Escala(22));
  end;
  NovoBotao(Self, Panel1, 'Marcar todos', 8, 362, 121, @MarcarTodosClick);
end;

procedure TfrmConf.MarcarTodosClick(Sender: TObject);
var
  I: Integer;
begin
  for I := Low(FTipos) to High(FTipos) do
    FTipos[I].Checked := True;
end;

procedure TfrmConf.FormCreate(Sender: TObject);
begin
  Modernizar;
end;

{ Visual moderno: cantos arredondados e botao Salvar arredondado no tema. }
procedure TfrmConf.Modernizar;
begin
  if FBtnSalvar = nil then
  begin
    FBtnSalvar := TColorSpeedButton.Create(Self);
    FBtnSalvar.Parent := Panel1;
    FBtnSalvar.SetBounds(Panel3.Left - 8, Panel3.Top, Panel3.Width + 8, Panel3.Height);
    FBtnSalvar.Caption := 'SALVAR (F12)';
    FBtnSalvar.Font.Style := [fsBold];
    FBtnSalvar.Cursor := crHandPoint;
    FBtnSalvar.OnClick := @Panel3Click;
    Panel3.Visible := False;
  end;
  if FBtnEsquecer = nil then
  begin
    FBtnEsquecer := TColorSpeedButton.Create(Self);
    FBtnEsquecer.Parent := Panel1;
    FBtnEsquecer.SetBounds(8, Panel3.Top, FBtnSalvar.Left - 16, Panel3.Height);
    FBtnEsquecer.Caption := 'ESQUECER LOGIN';
    FBtnEsquecer.Cursor := crHandPoint;
    FBtnEsquecer.ShowHint := True;
    FBtnEsquecer.OnClick := @EsquecerClick;
  end;
  CriarTipos;
  AplicarTema(Self);
end;

procedure TfrmConf.AtualizarBotaoEsquecer;
var
  Usuario: String;
begin
  if FBtnEsquecer = nil then Exit;
  Usuario := UsuarioLembrado;
  FBtnEsquecer.Enabled := Usuario <> '';
  if Usuario <> '' then
    FBtnEsquecer.Hint := 'Usuário lembrado: ' + Usuario + LineEnding +
      'Clique para voltar a pedir usuário e senha ao abrir o sistema.'
  else
    FBtnEsquecer.Hint := 'Nenhum usuário lembrado.';
end;

procedure TfrmConf.EsquecerClick(Sender: TObject);
var
  Usuario: String;
begin
  Usuario := UsuarioLembrado;
  if Usuario = '' then Exit;
  if MessageDlg('Esquecer login',
       'O sistema está entrando automaticamente com o usuário ' + Usuario +
       '.' + LineEnding + LineEnding +
       'Deseja esquecer esse login? Na próxima abertura serão pedidos ' +
       'usuário e senha, até alguém marcar "Lembrar do último usuário" ' +
       'novamente.', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  EsquecerLoginLembrado;
  GravaLog('Login lembrado de ' + Usuario + ' apagado nas configurações.',
    'INFO');
  AtualizarBotaoEsquecer;
  MessageDlg('Esquecer login', 'Pronto. Na próxima abertura o login e a ' +
    'senha serão pedidos.', mtInformation, [mbOK], 0);
end;

procedure TfrmConf.FormShow(Sender: TObject);
var
  Tipos: String;
  I: Integer;
begin
  SetWindowRgn(Handle, CreateRoundRectRgn(0, 0, Width + 1, Height + 1, 20, 20), True);
  AplicarTema(Self);
  AtualizarBotaoEsquecer;
      SpinEdit1.Value :=
      StrToIntDef(
        PLerINI(
          'DICASTRO',
          'TAM_FONTE',
          '9'
        ),
        9
      );

    SpinEdit2.Value :=
      StrToIntDef(
        PLerINI(
          'DICASTRO',
          'HIS_LINHAS',
          '9'
        ),
        9
      );


    ckInativos.Checked :=
      PLerINI(
        'DICASTRO',
        'MOSTRAR_INATIVOS',
        '0'
      ) <> '0';

  Tipos := TiposEscolhidos;
  for I := Low(FTipos) to High(FTipos) do
    FTipos[I].Checked := TipoMarcado(Tipos, TIPOS_PRODUTO[I].Codigo);
end;

procedure TfrmConf.Label2Click(Sender: TObject);
begin
  Salvar;
end;

end.

