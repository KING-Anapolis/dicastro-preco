unit uFrmCadastro;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, DB, SQLDB, Forms, Controls, Graphics, Dialogs, ExtCtrls,
  StdCtrls, DBCtrls, Buttons, ComCtrls, DBGrids, ColorSpeedButton, uDm, Windows,
  uGrupoEdit, uMarcaEdit, uSetorEdit, uSubGrupoEdit, ZDataset,
  ZAbstractRODataset, Variants, Math, LCLType;

type

  { TfrmCadastro }

  TfrmCadastro = class(TForm)
    btnEGrupo: TColorSpeedButton;
    btnEMarca: TColorSpeedButton;
    btnESetor: TColorSpeedButton;
    btnESubGrupo: TColorSpeedButton;
    btnIGrupo: TColorSpeedButton;
    btnIMarca: TColorSpeedButton;
    btnISetor: TColorSpeedButton;
    btnISubGrupo: TColorSpeedButton;
    btnSalvar: TColorSpeedButton;
    btnCancelar: TColorSpeedButton;
    cbbGrupo: TDBLookupComboBox;
    cbbMarca: TDBLookupComboBox;
    cbbSetor: TDBLookupComboBox;
    cbbSubGrupo: TDBLookupComboBox;
    dsUnidades: TDataSource;
    DBGrid1: TDBGrid;
    dsGrupo: TDataSource;
    dsMarca: TDataSource;
    dsProd: TDataSource;
    dsSubGrupo: TDataSource;
    dsSetor: TDataSource;
    edtCusto: TDBEdit;
    edtDescricao: TDBEdit;
    edtId: TDBEdit;
    edtMarkup: TEdit;
    edtReferencia: TDBEdit;
    edtVenda: TDBEdit;
    Label1: TLabel;
    Label10: TLabel;
    Label11: TLabel;
    Label2: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    Label5: TLabel;
    Label6: TLabel;
    Label7: TLabel;
    Label8: TLabel;
    Label9: TLabel;
    PageControl1: TPageControl;
    Panel1: TPanel;
    pnl_fundo: TPanel;
    TabSheet1: TTabSheet;
    TabSheet2: TTabSheet;
    qryUnidades: TZQuery;
    procedure btnEGrupoClick(Sender: TObject);
    procedure btnEMarcaClick(Sender: TObject);
    procedure btnESetorClick(Sender: TObject);
    procedure btnESubGrupoClick(Sender: TObject);
    procedure btnIGrupoClick(Sender: TObject);
    procedure btnIMarcaClick(Sender: TObject);
    procedure btnISetorClick(Sender: TObject);
    procedure btnISubGrupoClick(Sender: TObject);
    procedure btnSalvarClick(Sender: TObject);
    procedure btnCancelarClick(Sender: TObject);
    procedure cbbGrupoChange(Sender: TObject);
    procedure cbbMarcaChange(Sender: TObject);
    procedure cbbSetorChange(Sender: TObject);
    procedure cbbSubGrupoChange(Sender: TObject);
    procedure edtCustoChange(Sender: TObject);
    procedure edtCustoExit(Sender: TObject);
    procedure edtMarkupChange(Sender: TObject);
    procedure edtMarkupExit(Sender: TObject);
    procedure edtVendaChange(Sender: TObject);
    procedure edtVendaExit(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure PageControl1Change(Sender: TObject);
    procedure Panel1MouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure TabSheet2Show(Sender: TObject);
  private
    FMarkupDigitado: Boolean;
    procedure AplicarMarkup;
    procedure edtMarkupKeyPress(Sender: TObject; var Key: Char);
    procedure TeclaFormulario(Sender: TObject; var Key: Word;
      Shift: TShiftState);
  public
    procedure CarregaProduto(const ID: Integer);
    procedure FormataMoeda(const Edt: TDBEdit);
    procedure FormataMoedaE(const Edt: TEdit);
    procedure FormataMarkup;
    procedure ChangeMarkup;
    procedure CarregaSubGrupo;
    procedure AtualizaBotaoLookup(ALookup: TDBLookupComboBox;
              AButton: TColorSpeedButton);
  end;

var
  frmCadastro: TfrmCadastro;

implementation

{$R *.lfm}

uses uTema;

{ TfrmCadastro }

procedure TfrmCadastro.btnCancelarClick(Sender: TObject);
begin
  Self.Close;
end;

procedure TfrmCadastro.cbbGrupoChange(Sender: TObject);
begin
  CarregaSubGrupo;
  FMarkupDigitado := False;
  AtualizaBotaoLookup(cbbGrupo, btnEGrupo);
end;

procedure TfrmCadastro.cbbSubGrupoChange(Sender: TObject);
begin
  AtualizaBotaoLookup(cbbSubGrupo, btnESubGrupo);
end;

procedure TfrmCadastro.cbbMarcaChange(Sender: TObject);
begin
  AtualizaBotaoLookup(cbbMarca, btnEMarca);
end;

procedure TfrmCadastro.cbbSetorChange(Sender: TObject);
begin
  AtualizaBotaoLookup(cbbSetor, btnESetor);
end;

procedure TfrmCadastro.edtCustoChange(Sender: TObject);
begin
  ChangeMarkup;
end;

procedure TfrmCadastro.edtCustoExit(Sender: TObject);
begin
  FormataMoeda(edtCusto);
end;

procedure TfrmCadastro.edtMarkupChange(Sender: TObject);
begin
  if edtMarkup.Focused then
    FMarkupDigitado := True;
  FormataMarkup;
end;

procedure TfrmCadastro.edtMarkupExit(Sender: TObject);
begin
  AplicarMarkup;
  FormataMoedaE(edtMarkup);
  FormataMarkup;
end;

procedure TfrmCadastro.edtVendaChange(Sender: TObject);
begin
  ChangeMarkup;
end;

procedure TfrmCadastro.edtVendaExit(Sender: TObject);
begin
  FormataMoeda(edtVenda);
end;

procedure TfrmCadastro.FormShow(Sender: TObject);
begin
  KeyPreview := True;
  OnKeyDown := @TeclaFormulario;
  edtMarkup.OnKeyPress := @edtMarkupKeyPress;
  edtMarkup.ShowHint := True;
  edtMarkup.Hint := 'Digite o markup desejado e tecle Enter para calcular o preço de venda';
  FormataMoeda(edtCusto);
  FormataMoeda(edtVenda);
  FormataMoedaE(edtMarkup);
  FormataMarkup;
  CarregaSubGrupo;
  AtualizaBotaoLookup(cbbGrupo, btnEGrupo);
  AtualizaBotaoLookup(cbbSubGrupo, btnESubGrupo);
  AtualizaBotaoLookup(cbbMarca, btnEMarca);
  AtualizaBotaoLookup(cbbSetor, btnESetor);
end;

procedure TfrmCadastro.PageControl1Change(Sender: TObject);
begin

end;

procedure TfrmCadastro.Panel1MouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
    begin
      ReleaseCapture;
      PostMessage(Self.Handle, WM_SYSCOMMAND, $F012, 0);  // Move o Form inteiro
    end;
end;

{ Unidades de conversão com o custo calculado a partir do custo atual do
  produto (inclusive o que acabou de ser digitado). }
procedure TfrmCadastro.TabSheet2Show(Sender: TObject);

  procedure Coluna(const ACampo, ATitulo, AMascara: String; ALargura: Integer);
  var
    C: TColumn;
    Campo: TField;
  begin
    Campo := qryUnidades.FieldByName(ACampo);
    if (AMascara <> '') and (Campo is TNumericField) then
      TNumericField(Campo).DisplayFormat := AMascara;
    C := DBGrid1.Columns.Add;
    C.FieldName := ACampo;
    C.Title.Caption := ATitulo;
    C.Width := Scale96ToForm(ALargura);
  end;

begin
  qryUnidades.Close;
  qryUnidades.ParamByName('PROD').AsInteger := StrToIntDef(edtId.Text, 0);
  qryUnidades.ParamByName('CUSTO').AsFloat :=
    data.qryProdCad.FieldByName('PRD_PRECO_CUSTO').AsFloat;
  DBGrid1.Columns.Clear;
  qryUnidades.Open;
  DBGrid1.ReadOnly := True;
  Coluna('UNIDADE', 'UN', '', 42);
  Coluna('OPERACAO', 'Conversão', '', 90);
  Coluna('QUANTIDADE', 'Qtd.', '#,##0.###', 48);
  Coluna('CUSTO', 'R$ Custo', '#,##0.00', 72);
  Coluna('VENDA', 'R$ Venda', '#,##0.00', 72);
  Coluna('MARKUP', 'Markup %', '#,##0.0', 66);
  Coluna('COD_BARRAS', 'Cód. barras', '', 110);
end;

procedure TfrmCadastro.btnSalvarClick(Sender: TObject);
var
  Grupo: TField;
begin
  AplicarMarkup;
  if dsProd.DataSet.State in dsEditModes then
  begin
    { grupo, subgrupo, setor e marca são gravados pelos próprios combos; aqui
      só se limpa o subgrupo que ficou sobrando de outro grupo }
    Grupo := dsProd.DataSet.FieldByName('PRD_GRUPO');
    if (cbbSubGrupo.Text = '') and
       (VarToStr(Grupo.Value) <> VarToStr(Grupo.OldValue)) then
      dsProd.DataSet.FieldByName('PRD_SUBGRUPO').Clear;

    dsProd.DataSet.Post;
  end;

  ModalResult := mrOk;
end;

{ Preço sugerido: aplica o markup digitado sobre o custo. }
procedure TfrmCadastro.AplicarMarkup;
var
  Custo, Markup: Double;
begin
  if not FMarkupDigitado then Exit;
  FMarkupDigitado := False;
  Custo := StrToFloatDef(edtCusto.Text, 0);
  if not TryStrToFloat(Trim(edtMarkup.Text), Markup) then Exit;
  if (Custo <= 0) or (Markup <= -100) or not dsProd.DataSet.Active then Exit;
  if not (dsProd.DataSet.State in dsEditModes) then
    dsProd.DataSet.Edit;
  dsProd.DataSet.FieldByName('PRD_PRECO_VENDA').AsFloat :=
    { a folga compensa o erro binário: 121,575 arredonda para 121,58 }
    SimpleRoundTo(Custo * (1 + Markup / 100) + 1E-7, -2);
  FormataMoeda(edtVenda);
  FMarkupDigitado := False;
end;

procedure TfrmCadastro.edtMarkupKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    AplicarMarkup;
    edtMarkup.SelectAll;
  end;
end;

procedure TfrmCadastro.TeclaFormulario(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_F12 then
  begin
    Key := 0;
    btnSalvarClick(btnSalvar);
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

procedure TfrmCadastro.btnEGrupoClick(Sender: TObject);
begin
  with TfrmGrupo.Create(nil) do
  try
    EditarGrupo(cbbGrupo.KeyValue);
  finally
    Free;
  end;
  data.qryGrupo.Close;
  data.qryGrupo.SQL.Clear;
  data.qryGrupo.SQL.Text:= 'select * from tb_prod_grupo';
  data.qryGrupo.Open;
end;

procedure TfrmCadastro.btnEMarcaClick(Sender: TObject);
begin
  with TfrmMarca.Create(nil) do
  try
    EditarMarca(cbbMarca.KeyValue);
  finally
    Free;
  end;
  data.qryMarca.Close;
  data.qryMarca.SQL.Clear;
  data.qryMarca.SQL.Text:= 'select * from tb_prod_marca';
  data.qryMarca.Open;
end;

procedure TfrmCadastro.btnESetorClick(Sender: TObject);
begin
  with TfrmSetor.Create(nil) do
  try
    EditarSetor(cbbSetor.KeyValue);
  finally
    Free;
  end;
  data.qrySetor.Close;
  data.qrySetor.SQL.Clear;
  data.qrySetor.SQL.Text:= 'select * from tb_setor';
  data.qrySetor.Open;
end;

procedure TfrmCadastro.btnESubGrupoClick(Sender: TObject);
begin
  with TfrmSubGrupo.Create(nil) do
  try
    EditarSubGrupo(cbbSubGrupo.KeyValue);
  finally
    Free;
  end;
  CarregaSubGrupo;
end;

procedure TfrmCadastro.btnIGrupoClick(Sender: TObject);
begin
  with TfrmGrupo.Create(nil) do
  try
    NovoGrupo;
  finally
    Free;
  end;
  data.qryGrupo.Close;
  data.qryGrupo.SQL.Clear;
  data.qryGrupo.SQL.Text:= 'select * from tb_prod_grupo';
  data.qryGrupo.Open;
  data.zCon.ExecuteDirect(
  'UPDATE TB_SEQUENCIAL ' +
  'SET SEQ_SEQUENCIAL = COALESCE((SELECT MAX(PGRU_ID) FROM TB_PROD_GRUPO), 0) ' +
  'WHERE SEQ_TABELA = ''TB_PROD_GRUPO'''
   );
end;

procedure TfrmCadastro.btnIMarcaClick(Sender: TObject);
begin
  with TfrmMarca.Create(nil) do
  try
    NovaMarca;
  finally
    Free;
  end;
  data.qryMarca.Close;
  data.qryMarca.SQL.Clear;
  data.qryMarca.SQL.Text:= 'select * from tb_prod_marca';
  data.qryMarca.Open;
  data.zCon.ExecuteDirect(
  'UPDATE TB_SEQUENCIAL ' +
  'SET SEQ_SEQUENCIAL = COALESCE((SELECT MAX(PMAR_ID) FROM tb_prod_marca), 0) ' +
  'WHERE SEQ_TABELA = ''tb_prod_marca'''
   );
end;

procedure TfrmCadastro.btnISetorClick(Sender: TObject);
begin
  with TfrmSetor.Create(nil) do
  try
    NovoSetor;
  finally
    Free;
  end;
  data.qrySetor.Close;
  data.qrySetor.SQL.Clear;
  data.qrySetor.SQL.Text:= 'select * from tb_setor';
  data.qrySetor.Open;
  data.zCon.ExecuteDirect(
  'UPDATE TB_SEQUENCIAL ' +
  'SET SEQ_SEQUENCIAL = COALESCE((SELECT MAX(SET_ID) FROM TB_SETOR), 0) ' +
  'WHERE SEQ_TABELA = ''TB_SETOR'''
   );
end;

procedure TfrmCadastro.btnISubGrupoClick(Sender: TObject);
begin
  with TfrmSubGrupo.Create(nil) do
  try
    NovoSubGrupo;
  finally
    Free;
  end;
  CarregaSubGrupo;
  data.zCon.ExecuteDirect(
  'UPDATE TB_SEQUENCIAL ' +
  'SET SEQ_SEQUENCIAL = COALESCE((SELECT MAX(PSGR_ID) FROM TB_PROD_SUB_GRUPO), 0) ' +
  'WHERE SEQ_TABELA = ''TB_PROD_SUB_GRUPO'''
   );
end;

procedure TfrmCadastro.CarregaProduto(const ID: Integer);
begin
  data.qryProdCad.Close;
  data.qryProdCad.ParamByName('ID').Value:= ID;
  data.qryProdCad.Open;
end;

procedure TfrmCadastro.FormataMoeda(const Edt: TDBEdit);
begin
  Edt.Text := FloatToStrF(StrToFloat(Edt.Text),ffFixed,15,2);
end;

procedure TfrmCadastro.FormataMoedaE(const Edt: TEdit);
begin
  Edt.Text := FloatToStrF(StrToFloat(Edt.Text),ffFixed,15,2);
end;

procedure TfrmCadastro.FormataMarkup;
var
  V: Double;
  Fundo, Texto: TColor;
begin
  V := StrToFloatDef(edtMarkup.Text, 0);
  CorMarkup(V, Fundo, Texto);  { mesmas cores/limites do tema }
  edtMarkup.Color := Fundo;
  edtMarkup.Font.Color := Texto;
  edtMarkup.Font.Style := [fsBold];
end;

procedure TfrmCadastro.ChangeMarkup;
var
  Custo, Venda, Markup: Double;
begin
  Custo := StrToFloatDef(edtCusto.Text, 0);
  Venda := StrToFloatDef(edtVenda.Text, 0);

  if Custo > 0 then
    Markup := ((Venda - Custo) / Custo) * 100
  else
    Markup := 0;

  edtMarkup.Text := FormatFloat('0.00', Markup);
end;

procedure TfrmCadastro.CarregaSubGrupo;
begin
  if cbbGrupo.KeyValue > 0 then
    begin
      data.qrySubGrupo.Close;
      data.qrySubGrupo.SQL.Text :=
      'select * from tb_prod_sub_grupo '+
      'WHERE PSGR_GRUPO = :ID';
      data.qrySubGrupo.ParamByName('ID').AsInteger := cbbGrupo.KeyValue;
      data.qrySubGrupo.Open;
    end;
end;

procedure TfrmCadastro.AtualizaBotaoLookup(ALookup: TDBLookupComboBox;
  AButton: TColorSpeedButton);
begin
  AButton.Visible :=
    (not VarIsNull(ALookup.KeyValue)) and
    (VarToStr(ALookup.KeyValue) <> '') and
    (ALookup.KeyValue > 0);
end;

end.

