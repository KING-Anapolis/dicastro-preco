unit uReajuste;

{ Alerta de reajuste: produtos ativos com markup abaixo do mínimo ou cujo custo
  de compra subiu no período. Somente leitura; o preço é alterado no cadastro. }

{$mode ObjFPC}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, DB, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  DBGrids, Grids, LCLType, ZDataset;

type
  TEditarProdutoEvent = procedure(AProduto: Integer) of object;
  TGraficoProdutoEvent = procedure(AProduto: Integer;
    const ADescricao: String) of object;

  { TfrmReajuste }

  TfrmReajuste = class(TForm)
  private
    FRodape: TLabel;
    FMinimo: TEdit;
    FDias: TComboBox;
    FPorMarkup: TCheckBox;
    FPorCusto: TCheckBox;
    FFonte: TDataSource;
    FConsulta: TZQuery;
    FGrade: TDBGrid;
    FOnEditar: TEditarProdutoEvent;
    FOnGrafico: TGraficoProdutoEvent;
    FOnAtualizado: TNotifyEvent;
    function Minimo: Integer;
    function Dias: Integer;
    procedure NovaColuna(const ACampo, ATitulo: String; ALargura: Integer);
    procedure AoExibir(Sender: TObject);
    procedure AtualizarClick(Sender: TObject);
    procedure EditarClick(Sender: TObject);
    procedure GraficoClick(Sender: TObject);
    procedure GradeCelula(Sender: TObject; const Rect: TRect; DataCol: Integer;
      Column: TColumn; State: TGridDrawState);
    procedure TeclaFormulario(Sender: TObject; var Key: Word;
      Shift: TShiftState);
  public
    constructor Create(AOwner: TComponent); override;
    procedure Atualizar;
    function ProdutoAtual: Integer;
    function Subtitulo: String;
    procedure EditarAtual;
    procedure GraficoAtual;
    property Grade: TDBGrid read FGrade;
    property OnEditar: TEditarProdutoEvent read FOnEditar write FOnEditar;
    property OnGrafico: TGraficoProdutoEvent read FOnGrafico write FOnGrafico;
    { disparado após cada consulta, para o ajuste das colunas }
    property OnAtualizado: TNotifyEvent read FOnAtualizado write FOnAtualizado;
  end;

implementation

uses
  uDm, uTema, uTipoProduto, uFuncoes, uConexao, uJanela;

const
  { custo registrado numa compra do produto da linha }
  CUSTO_MOV =
    '(SELECT FIRST 1 CAST(COALESCE(NULLIF(C.PRDC_PRECO_CUSTO_NOVO, 0),' +
    '    NULLIF(C.PRDC_PRECO_CUSTO_LIQ, 0)) AS DOUBLE PRECISION)' +
    '  FROM TB_PRODUTO_CUSTO C' +
    '  WHERE C.PRDC_EMPRESA = 1 AND C.PRDC_PRODUTO = P.PRD_ID' +
    '    AND C.PRDC_ORIGEM IN (''NF.REC'', ''COMPRA'')' +
    '    AND COALESCE(NULLIF(C.PRDC_PRECO_CUSTO_NOVO, 0),' +
    '                 NULLIF(C.PRDC_PRECO_CUSTO_LIQ, 0)) IS NOT NULL';
  NO_PERIODO = ' AND C.PRDC_DT_MOVIMENTO >= CAST(:CORTE AS DATE)';
  ANTERIOR = ' AND C.PRDC_DT_MOVIMENTO < CAST(:CORTE AS DATE)';
  RECENTE = ' ORDER BY C.PRDC_DT_MOVIMENTO DESC, C.PRDC_SEQUENCIA DESC)';
  ANTIGO = ' ORDER BY C.PRDC_DT_MOVIMENTO, C.PRDC_SEQUENCIA)';

  { Subconsultas por produto usam o índice da tabela de custos; juntar CTEs
    com funções de janela levava minutos numa base com milhares de produtos. }
  SQL_REAJUSTE =
    'WITH COMPRAS AS (' +
    '  SELECT P.PRD_ID, P.PRD_DESCRICAO, P.PRD_UN_VENDA,' +
    '    CAST(P.PRD_PRECO_CUSTO AS DOUBLE PRECISION) AS CUSTO,' +
    '    CAST(P.PRD_PRECO_VENDA AS DOUBLE PRECISION) AS VENDA,' +
    CUSTO_MOV + NO_PERIODO + RECENTE + ' AS CUSTO_ULTIMO,' +
    { custo que valia antes do período; sem ele, a primeira compra do período }
    '    COALESCE(' + CUSTO_MOV + ANTERIOR + RECENTE + ', ' +
    CUSTO_MOV + NO_PERIODO + ANTIGO + ') AS CUSTO_ANTERIOR,' +
    '    (SELECT MAX(C.PRDC_DT_MOVIMENTO) FROM TB_PRODUTO_CUSTO C' +
    '      WHERE C.PRDC_EMPRESA = 1 AND C.PRDC_PRODUTO = P.PRD_ID' +
    '        AND C.PRDC_ORIGEM IN (''NF.REC'', ''COMPRA'')' + NO_PERIODO +
    '    ) AS ULTIMA_COMPRA' +
    '  FROM TB_PRODUTO P' +
    '  WHERE P.PRD_STATUS = ''A''' +
    { insumo, ativo etc. sem preço de venda não tem o que reajustar }
    '    AND (P.PRD_TIPO_PRODUTO = ''N'' OR P.PRD_PRECO_VENDA > 0)' + LineEnding +
    '    AND 1 = 1 ' + MARCA_TIPO + LineEnding +
    '),' +
    'BASE AS (' +
    '  SELECT X.*,' +
    '    CASE WHEN X.CUSTO > 0 THEN (X.VENDA - X.CUSTO) / X.CUSTO * 100 END AS MARKUP,' +
    '    CASE WHEN X.CUSTO_ANTERIOR > 0 THEN' +
    '      (X.CUSTO_ULTIMO - X.CUSTO_ANTERIOR) / X.CUSTO_ANTERIOR * 100 END AS VARIACAO' +
    '  FROM COMPRAS X),' +
    'MARCADO AS (' +
    '  SELECT B.*,' +
    '    CASE WHEN :VER_MARKUP = 1 AND B.MARKUP < CAST(:MINIMO AS DOUBLE PRECISION)' +
    '      THEN 1 ELSE 0 END AS BAIXO,' +
    '    CASE WHEN :VER_CUSTO = 1 AND B.VARIACAO > 0.005 THEN 1 ELSE 0 END AS SUBIU' +
    '  FROM BASE B) ' +
    'SELECT M.PRD_ID, M.PRD_DESCRICAO, M.PRD_UN_VENDA, M.CUSTO, M.VENDA, M.MARKUP,' +
    '  M.CUSTO_ANTERIOR, M.VARIACAO, M.ULTIMA_COMPRA,' +
    { abaixo do mínimo: preço que atinge o mínimo; só alta de custo: repassa a alta }
    { alta acima de 50% costuma ser troca de unidade na compra: não sugere }
    '  CAST(CASE WHEN M.BAIXO = 1' +
    '    THEN M.CUSTO * (1 + CAST(:MINIMO AS DOUBLE PRECISION) / 100)' +
    '    WHEN M.VARIACAO <= 50 THEN M.VENDA * (1 + M.VARIACAO / 100)' +
    '    END AS DOUBLE PRECISION) AS SUGERIDO,' +
    '  CAST(CASE WHEN M.BAIXO = 1 AND M.SUBIU = 1 THEN ''Markup baixo e custo subiu''' +
    '    WHEN M.BAIXO = 1 THEN ''Markup baixo''' +
    '    WHEN M.VARIACAO > 50 THEN ''Conferir unidade da compra''' +
    '    ELSE ''Custo subiu'' END AS VARCHAR(40)) AS MOTIVO ' +
    'FROM MARCADO M ' +
    'WHERE M.BAIXO = 1 OR M.SUBIU = 1 ' +
    'ORDER BY M.PRD_DESCRICAO';

{ TfrmReajuste }

function TfrmReajuste.Minimo: Integer;
begin
  Result := StrToIntDef(Trim(FMinimo.Text), 30);
end;

function TfrmReajuste.Dias: Integer;
begin
  Result := StrToIntDef(FDias.Text, 30);
end;

procedure TfrmReajuste.NovaColuna(const ACampo, ATitulo: String;
  ALargura: Integer);
var
  Coluna: TColumn;
begin
  Coluna := FGrade.Columns.Add;
  Coluna.FieldName := ACampo;
  Coluna.Title.Caption := ATitulo;
  Coluna.Width := Escala(ALargura);
end;

constructor TfrmReajuste.Create(AOwner: TComponent);
var
  Corpo, Cartao, Base: TPanel;
  Salvo: String;
begin
  inherited CreateNew(AOwner);
  Corpo := MontarJanela(Self, 'Alerta de reajuste de preços', 1180, 660);
  OnKeyDown := @TeclaFormulario;
  { consulta com a janela já no tamanho final, para as colunas a preencherem }
  OnShow := @AoExibir;

  Cartao := NovoCartao(Self, Corpo, 86);
  NovoRotulo(Self, Cartao, 'Markup mínimo %', 28, 18);
  FMinimo := TEdit.Create(Self);
  FMinimo.Parent := Cartao;
  FMinimo.NumbersOnly := True;
  FMinimo.MaxLength := 4;
  FMinimo.Text := PLerINI('DICASTRO', 'MARKUP_MINIMO', '30');
  FMinimo.SetBounds(Escala(28), Escala(40), Escala(100), Escala(25));

  NovoRotulo(Self, Cartao, 'Alta de custo (dias)', 150, 18);
  FDias := TComboBox.Create(Self);
  FDias.Parent := Cartao;
  FDias.Style := csDropDownList;
  FDias.Items.CommaText := '7,15,30,60,90,180,365';
  Salvo := PLerINI('DICASTRO', 'REAJUSTE_DIAS', '30');
  if FDias.Items.IndexOf(Salvo) < 0 then FDias.Items.Add(Salvo);
  FDias.ItemIndex := FDias.Items.IndexOf(Salvo);
  FDias.SetBounds(Escala(150), Escala(40), Escala(120), Escala(25));

  FPorMarkup := TCheckBox.Create(Self);
  FPorMarkup.Name := 'chkMarkup';
  FPorMarkup.Parent := Cartao;
  FPorMarkup.Caption := 'Markup abaixo do mínimo';
  FPorMarkup.Checked := True;
  FPorMarkup.SetBounds(Escala(300), Escala(20), Escala(220), Escala(22));
  FPorCusto := TCheckBox.Create(Self);
  FPorCusto.Name := 'chkCusto';
  FPorCusto.Parent := Cartao;
  FPorCusto.Caption := 'Custo subiu no período';
  FPorCusto.Checked := True;
  FPorCusto.SetBounds(Escala(300), Escala(48), Escala(220), Escala(22));

  NovoBotao(Self, Cartao, 'Aplicar filtros', 550, 32, 140, @AtualizarClick);
  NovoBotao(Self, Cartao, 'Abrir cadastro', 700, 32, 140, @EditarClick);
  NovoBotao(Self, Cartao, 'Gráfico (Ctrl+G)', 850, 32, 150, @GraficoClick);

  Base := TPanel.Create(Self);
  Base.Parent := Corpo;
  Base.Align := alBottom;
  Base.Height := Escala(32);
  Base.BevelOuter := bvNone;
  FRodape := TLabel.Create(Self);
  FRodape.Parent := Base;
  FRodape.Align := alClient;
  FRodape.Layout := tlCenter;
  FRodape.BorderSpacing.Left := Escala(12);

  FConsulta := TZQuery.Create(Self);
  FConsulta.Connection := data.zCon;
  FConsulta.ReadOnly := True;
  FConsulta.SQL.Text := SQL_REAJUSTE;
  FFonte := TDataSource.Create(Self);
  FFonte.DataSet := FConsulta;

  FGrade := TDBGrid.Create(Self);
  FGrade.Name := 'dbgReajuste';
  FGrade.Parent := Corpo;
  FGrade.Align := alClient;
  FGrade.BorderSpacing.Left := Escala(8);
  FGrade.BorderSpacing.Right := Escala(8);
  FGrade.BorderSpacing.Top := Escala(4);
  FGrade.DefaultRowHeight := Escala(27);
  FGrade.ReadOnly := True;
  FGrade.Options := FGrade.Options + [dgRowSelect] - [dgEditing, dgIndicator];
  FGrade.DataSource := FFonte;
  FGrade.OnDblClick := @EditarClick;
  FGrade.OnDrawColumnCell := @GradeCelula;
  NovaColuna('PRD_ID', 'Código', 70);
  NovaColuna('PRD_DESCRICAO', 'Descrição', 270);
  NovaColuna('PRD_UN_VENDA', 'Un', 45);
  NovaColuna('CUSTO', 'R$ Custo', 80);
  NovaColuna('VENDA', 'R$ Venda', 80);
  NovaColuna('MARKUP', 'Markup %', 80);
  NovaColuna('CUSTO_ANTERIOR', 'Custo anterior', 95);
  NovaColuna('VARIACAO', 'Alta %', 70);
  NovaColuna('ULTIMA_COMPRA', 'Última compra', 95);
  NovaColuna('SUGERIDO', 'Preço sugerido', 100);
  NovaColuna('MOTIVO', 'Motivo', 180);
end;

procedure TfrmReajuste.Atualizar;
var
  Produto: Integer;

  procedure Formato(const ACampo, AMascara: String);
  var
    Campo: TField;
  begin
    Campo := FConsulta.FindField(ACampo);
    if Campo is TNumericField then
      TNumericField(Campo).DisplayFormat := AMascara;
  end;

begin
  if not Conexao.Recuperando and not Conexao.Garantir then Exit;
  Produto := ProdutoAtual;
  FMinimo.Text := IntToStr(Minimo);
  PGravaINI('DICASTRO', 'MARKUP_MINIMO', FMinimo.Text);
  PGravaINI('DICASTRO', 'REAJUSTE_DIAS', IntToStr(Dias));

  Screen.Cursor := crHourGlass;
  FConsulta.DisableControls;
  try
    FConsulta.Close;
    AplicarFiltroTipo(FConsulta.SQL, '    AND ');
    FConsulta.ParamByName('CORTE').AsDate := Date - Dias;
    FConsulta.ParamByName('MINIMO').AsFloat := Minimo;
    FConsulta.ParamByName('VER_MARKUP').AsInteger := Ord(FPorMarkup.Checked);
    FConsulta.ParamByName('VER_CUSTO').AsInteger := Ord(FPorCusto.Checked);
    FConsulta.Open;
    FConsulta.FetchAll;
    Formato('CUSTO', '#,##0.00');
    Formato('VENDA', '#,##0.00');
    Formato('MARKUP', '#,##0.0');
    Formato('CUSTO_ANTERIOR', '#,##0.00');
    Formato('VARIACAO', '#,##0.0');
    Formato('SUGERIDO', '#,##0.00');
    if Produto > 0 then
      FConsulta.Locate('PRD_ID', Produto, []);
  finally
    FConsulta.EnableControls;
    Screen.Cursor := crDefault;
  end;

  FRodape.Caption := Format('%d produto(s)  •  Sem preço sugerido quando a ' +
    'alta passa de 50%%  •  Duplo clique abre o cadastro', [FConsulta.RecordCount]);
  if Assigned(FOnAtualizado) then
    FOnAtualizado(Self);
end;

function TfrmReajuste.ProdutoAtual: Integer;
begin
  if FConsulta.Active and not FConsulta.IsEmpty then
    Result := FConsulta.FieldByName('PRD_ID').AsInteger
  else
    Result := 0;
end;

function TfrmReajuste.Subtitulo: String;
begin
  Result := Format('Markup mínimo: %d%%    Alta de custo: últimos %d dias',
    [Minimo, Dias]);
end;

procedure TfrmReajuste.EditarAtual;
begin
  if (ProdutoAtual = 0) or not Assigned(FOnEditar) then Exit;
  FOnEditar(ProdutoAtual);
  Atualizar;
end;

procedure TfrmReajuste.GraficoAtual;
begin
  if (ProdutoAtual = 0) or not Assigned(FOnGrafico) then Exit;
  FOnGrafico(ProdutoAtual, FConsulta.FieldByName('PRD_DESCRICAO').AsString);
end;

procedure TfrmReajuste.AoExibir(Sender: TObject);
begin
  Atualizar;
end;

procedure TfrmReajuste.AtualizarClick(Sender: TObject);
begin
  Atualizar;
end;

procedure TfrmReajuste.EditarClick(Sender: TObject);
begin
  EditarAtual;
end;

procedure TfrmReajuste.GraficoClick(Sender: TObject);
begin
  GraficoAtual;
end;

procedure TfrmReajuste.GradeCelula(Sender: TObject; const Rect: TRect;
  DataCol: Integer; Column: TColumn; State: TGridDrawState);
var
  Cor: TColor;
  Estilo: TFontStyles;
begin
  Cor := clDefault;
  Estilo := [];
  if Assigned(Column.Field) and not Column.Field.IsNull then
    if SameText(Column.FieldName, 'MARKUP') then
    begin
      Cor := CorFaixaMarkup(Column.Field.AsFloat);
      Estilo := [fsBold];
    end
    else if SameText(Column.FieldName, 'VARIACAO') and
            (Column.Field.AsFloat > 0.005) then
      Cor := Paleta.Alerta
    else if SameText(Column.FieldName, 'SUGERIDO') then
      Estilo := [fsBold];
  PintarCelulaModerna(FGrade, Rect, Column, State, Cor, Estilo);
end;

procedure TfrmReajuste.TeclaFormulario(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end
  else if (Key = Ord('G')) and (ssCtrl in Shift) then
  begin
    Key := 0;
    GraficoAtual;
  end;
end;

end.
