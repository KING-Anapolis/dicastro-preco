unit uGraficoProduto;

{ Evolução mensal do preço de venda e do custo de um produto, a partir das
  vendas faturadas (médias ponderadas pela quantidade, na unidade de venda). }

{$mode ObjFPC}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, DateUtils, Math, Forms, Controls, Graphics, StdCtrls,
  ExtCtrls, Grids, Types, LCLType, ZDataset, ColorSpeedButton;

type
  TPontoMes = record
    Mes: TDateTime;
    TemPreco, TemCusto: Boolean;
    Preco, Custo: Double;
  end;

  { TfrmGraficoProduto }

  TfrmGraficoProduto = class(TForm)
  private
    FMeses: Integer;
    FBotoes: array[0..2] of TColorSpeedButton;
    FArea: TPaintBox;
    FTabela: TStringGrid;
    FPontos: array of TPontoMes;
    FProduto: Integer;
    FSobre: Integer;
    FEsquerda, FDireita: Integer;
    procedure MarcarPeriodo;
    procedure AoExibir(Sender: TObject);
    function CorPreco: TColor;
    function CorCusto: TColor;
    function PosX(AIndice: Integer): Integer;
    procedure Carregar;
    procedure MontarTabela;
    procedure PeriodoClick(Sender: TObject);
    procedure Pintar(Sender: TObject);
    procedure MouseMoveu(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure MouseSaiu(Sender: TObject);
    procedure TeclaFormulario(Sender: TObject; var Key: Word;
      Shift: TShiftState);
  public
    constructor Create(AOwner: TComponent); override;
    procedure Mostrar(AProduto: Integer; const ADescricao: String);
    { carrega sem exibir }
    procedure Preparar(AProduto: Integer; const ADescricao: String);
  end;

implementation

uses
  BGRABitmap, BGRABitmapTypes, uDm, uTema, uConexao, uJanela;

const
  SQL_GRAFICO =
    'SELECT EXTRACT(YEAR FROM V.PEV_DT_FATURAMENTO) AS ANO,' +
    '       EXTRACT(MONTH FROM V.PEV_DT_FATURAMENTO) AS MES,' +
    '  CAST(SUM(CAST(I.PEVI_VALOR_UNITARIO AS DOUBLE PRECISION) * I.PEVI_QUANTIDADE)' +
    '       / NULLIF(SUM(I.PEVI_QUANTIDADE), 0) AS DOUBLE PRECISION) AS PRECO,' +
    '  CAST(SUM(CASE WHEN I.PEVI_VALOR_CUSTO_UNITARIO > 0' +
    '         THEN CAST(I.PEVI_VALOR_CUSTO_UNITARIO AS DOUBLE PRECISION) * I.PEVI_QUANTIDADE END)' +
    '       / NULLIF(SUM(CASE WHEN I.PEVI_VALOR_CUSTO_UNITARIO > 0' +
    '         THEN I.PEVI_QUANTIDADE END), 0) AS DOUBLE PRECISION) AS CUSTO ' +
    'FROM TB_PEDIDO_VENDA_ITEM I ' +
    'JOIN TB_PEDIDO_VENDA V ON V.PEV_ID = I.PEVI_PEDIDO_VENDA ' +
    'JOIN TB_PRODUTO P ON P.PRD_ID = I.PEVI_PRODUTO ' +
    'WHERE V.PEV_STATUS = ''F'' AND I.PEVI_PRODUTO = :PRODUTO ' +
    '  AND I.PEVI_UN_VENDA = P.PRD_UN_VENDA ' +
    '  AND V.PEV_DT_FATURAMENTO >= :INICIO ' +
    'GROUP BY 1, 2 ORDER BY 1, 2';

function Moeda(AValor: Double): String;
begin
  Result := 'R$ ' + FormatFloat('#,##0.00', AValor);
end;

function NomeMes(AData: TDateTime): String;
begin
  Result := FormatDateTime('mm"/"yy', AData);
end;

{ TfrmGraficoProduto }

{ par validado para daltonismo e contraste nos dois temas }
function TfrmGraficoProduto.CorPreco: TColor;
begin
  if TemaEscuro then Result := RGBToColor($39, $87, $E5)
  else Result := RGBToColor($2A, $78, $D6);
end;

function TfrmGraficoProduto.CorCusto: TColor;
begin
  if TemaEscuro then Result := RGBToColor($D9, $59, $26)
  else Result := RGBToColor($EB, $68, $34);
end;

constructor TfrmGraficoProduto.Create(AOwner: TComponent);
const
  MESES: array[0..2] of Integer = (6, 12, 24);
var
  Corpo, Cartao: TPanel;
  I: Integer;
begin
  inherited CreateNew(AOwner);
  Corpo := MontarJanela(Self, 'Custo e preço', 940, 640);
  OnKeyDown := @TeclaFormulario;
  FSobre := -1;
  FMeses := 12;

  Cartao := NovoCartao(Self, Corpo, 62);
  NovoRotulo(Self, Cartao, 'Período', 28, 23);
  for I := 0 to 2 do
  begin
    FBotoes[I] := NovoBotao(Self, Cartao, IntToStr(MESES[I]) + ' meses',
      96 + I * 108, 16, 100, @PeriodoClick);
    FBotoes[I].Tag := MESES[I];
  end;

  FTabela := TStringGrid.Create(Self);
  FTabela.Parent := Corpo;
  FTabela.Align := alBottom;
  FTabela.Height := Escala(184);
  FTabela.BorderSpacing.Around := Escala(8);
  FTabela.ColCount := 4;
  FTabela.FixedCols := 0;
  FTabela.FixedRows := 1;
  FTabela.AutoFillColumns := True;
  FTabela.ScrollBars := ssAutoVertical;
  EstilizarTabela(FTabela);

  FArea := TPaintBox.Create(Self);
  FArea.Parent := Corpo;
  FArea.Align := alClient;
  FArea.BorderSpacing.Left := Escala(8);
  FArea.BorderSpacing.Right := Escala(8);
  FArea.BorderSpacing.Top := Escala(4);
  FArea.OnPaint := @Pintar;
  FArea.OnMouseMove := @MouseMoveu;
  FArea.OnMouseLeave := @MouseSaiu;
end;

{ o período escolhido fica preenchido em azul }
procedure TfrmGraficoProduto.MarcarPeriodo;
var
  I: Integer;
  Fundo, Texto: TColor;
begin
  for I := 0 to 2 do
  begin
    if FBotoes[I].Tag = FMeses then
    begin
      Fundo := Paleta.Destaque;
      Texto := clWhite;
    end
    else
    begin
      Fundo := Paleta.Zebra;
      Texto := Paleta.Texto;
    end;
    FBotoes[I].StateNormal.Color := Fundo;
    FBotoes[I].StateNormal.BorderColor := Paleta.Borda;
    if FBotoes[I].Tag = FMeses then
      FBotoes[I].StateHover.Color := Fundo
    else
      FBotoes[I].StateHover.Color := Paleta.Selecao;
    FBotoes[I].Font.Color := Texto;
    FBotoes[I].Invalidate;
  end;
end;

procedure TfrmGraficoProduto.AoExibir(Sender: TObject);
begin
  MarcarPeriodo;
end;

procedure TfrmGraficoProduto.Preparar(AProduto: Integer;
  const ADescricao: String);
begin
  FProduto := AProduto;
  MudarTitulo(Self, 'Custo e preço  •  ' + ADescricao);
  Carregar;
end;

procedure TfrmGraficoProduto.Mostrar(AProduto: Integer;
  const ADescricao: String);
begin
  if not Conexao.Garantir then Exit;
  Preparar(AProduto, ADescricao);
  OnShow := @AoExibir;
  ShowModal;
end;

procedure TfrmGraficoProduto.Carregar;
var
  Consulta: TZQuery;
  Meses, I, Indice: Integer;
  Inicio: TDateTime;
begin
  Meses := FMeses;
  MarcarPeriodo;
  Inicio := IncMonth(StartOfTheMonth(Date), -(Meses - 1));
  FSobre := -1;
  SetLength(FPontos, 0);
  SetLength(FPontos, Meses);
  for I := 0 to Meses - 1 do
    FPontos[I].Mes := IncMonth(Inicio, I);

  Consulta := TZQuery.Create(nil);
  try
    Consulta.Connection := data.zCon;
    Consulta.SQL.Text := SQL_GRAFICO;
    Consulta.ParamByName('PRODUTO').AsInteger := FProduto;
    Consulta.ParamByName('INICIO').AsDate := Inicio;
    Consulta.Open;
    while not Consulta.EOF do
    begin
      Indice := (Consulta.FieldByName('ANO').AsInteger - YearOf(Inicio)) * 12 +
        Consulta.FieldByName('MES').AsInteger - MonthOf(Inicio);
      if (Indice >= 0) and (Indice < Meses) then
      begin
        FPontos[Indice].TemPreco := not Consulta.FieldByName('PRECO').IsNull;
        FPontos[Indice].Preco := Consulta.FieldByName('PRECO').AsFloat;
        FPontos[Indice].TemCusto := not Consulta.FieldByName('CUSTO').IsNull;
        FPontos[Indice].Custo := Consulta.FieldByName('CUSTO').AsFloat;
      end;
      Consulta.Next;
    end;
  finally
    Consulta.Free;
  end;
  MontarTabela;
  FArea.Invalidate;
end;

procedure TfrmGraficoProduto.MontarTabela;
var
  I, Linha: Integer;
begin
  FTabela.RowCount := 1;
  FTabela.Cells[0, 0] := 'Mês';
  FTabela.Cells[1, 0] := 'Preço médio de venda';
  FTabela.Cells[2, 0] := 'Custo médio';
  FTabela.Cells[3, 0] := 'Markup %';
  { mais recente primeiro }
  for I := High(FPontos) downto 0 do
  begin
    if not (FPontos[I].TemPreco or FPontos[I].TemCusto) then Continue;
    Linha := FTabela.RowCount;
    FTabela.RowCount := Linha + 1;
    FTabela.Cells[0, Linha] := NomeMes(FPontos[I].Mes);
    if FPontos[I].TemPreco then
      FTabela.Cells[1, Linha] := Moeda(FPontos[I].Preco);
    if FPontos[I].TemCusto then
      FTabela.Cells[2, Linha] := Moeda(FPontos[I].Custo);
    if FPontos[I].TemPreco and FPontos[I].TemCusto and (FPontos[I].Custo > 0) then
      FTabela.Cells[3, Linha] := FormatFloat('0.0',
        (FPontos[I].Preco - FPontos[I].Custo) / FPontos[I].Custo * 100);
  end;
end;

procedure TfrmGraficoProduto.PeriodoClick(Sender: TObject);
begin
  if not Conexao.Garantir then Exit;
  FMeses := TComponent(Sender).Tag;
  Carregar;
end;

function TfrmGraficoProduto.PosX(AIndice: Integer): Integer;
begin
  if Length(FPontos) < 2 then Exit(FEsquerda);
  Result := FEsquerda + AIndice * (FDireita - FEsquerda) div High(FPontos);
end;

procedure TfrmGraficoProduto.Pintar(Sender: TObject);
var
  Imagem: TBGRABitmap;
  Minimo, Maximo, Passo, Base, Valor: Double;
  Topo, Fundo, I, Y, Salto, XLeg: Integer;
  C: TCanvas;

  function PosY(AValor: Double): Integer;
  begin
    Result := Fundo - Round((AValor - Minimo) / (Maximo - Minimo) * (Fundo - Topo));
  end;

  procedure Considerar(AValor: Double);
  begin
    if AValor < Minimo then Minimo := AValor;
    if AValor > Maximo then Maximo := AValor;
  end;

  procedure Serie(ACusto: Boolean; ACor: TColor);
  var
    K, Anterior: Integer;
    V, VAnt: Double;
    Tem: Boolean;
  begin
    Anterior := -1;
    VAnt := 0;
    for K := 0 to High(FPontos) do
    begin
      if ACusto then
      begin
        Tem := FPontos[K].TemCusto;
        V := FPontos[K].Custo;
      end
      else
      begin
        Tem := FPontos[K].TemPreco;
        V := FPontos[K].Preco;
      end;
      if not Tem then Continue;
      if Anterior >= 0 then
        Imagem.DrawLineAntialias(PosX(Anterior), PosY(VAnt), PosX(K), PosY(V),
          ColorToBGRA(ACor), Escala(2));
      Anterior := K;
      VAnt := V;
    end;
    { marcadores por cima das linhas, com anel na cor do fundo }
    for K := 0 to High(FPontos) do
    begin
      if ACusto then
      begin
        Tem := FPontos[K].TemCusto;
        V := FPontos[K].Custo;
      end
      else
      begin
        Tem := FPontos[K].TemPreco;
        V := FPontos[K].Preco;
      end;
      if not Tem then Continue;
      Imagem.FillEllipseAntialias(PosX(K), PosY(V), Escala(6), Escala(6),
        ColorToBGRA(ColorToRGB(Paleta.Superficie)));
      Imagem.FillEllipseAntialias(PosX(K), PosY(V), Escala(4), Escala(4),
        ColorToBGRA(ACor));
    end;
  end;

  procedure Legenda(const ATexto: String; ACor: TColor);
  begin
    C.Brush.Style := bsSolid;
    C.Brush.Color := ACor;
    C.FillRect(XLeg, Escala(14), XLeg + Escala(16), Escala(18));
    C.Brush.Style := bsClear;
    C.TextOut(XLeg + Escala(22), Escala(8), ATexto);
    Inc(XLeg, Escala(46) + C.TextWidth(ATexto));
  end;

  procedure Dica;
  var
    Linhas: array[0..2] of String;
    K, L, X, Largura, Altura: Integer;
    P: TPontoMes;
  begin
    P := FPontos[FSobre];
    Linhas[0] := NomeMes(P.Mes);
    if P.TemPreco then Linhas[1] := 'Preço: ' + Moeda(P.Preco)
    else Linhas[1] := 'Preço: sem vendas';
    if P.TemCusto then Linhas[2] := 'Custo: ' + Moeda(P.Custo)
    else Linhas[2] := 'Custo: sem registro';
    Largura := 0;
    for K := 0 to 2 do
      Largura := Max(Largura, C.TextWidth(Linhas[K]));
    Inc(Largura, Escala(20));
    Altura := Escala(66);
    X := PosX(FSobre) + Escala(12);
    if X + Largura > FArea.Width then
      X := PosX(FSobre) - Escala(12) - Largura;
    L := Topo + Escala(6);
    C.Brush.Style := bsSolid;
    C.Brush.Color := Paleta.Superficie;
    C.Pen.Color := Paleta.Borda;
    C.Rectangle(X, L, X + Largura, L + Altura);
    C.Brush.Style := bsClear;
    for K := 0 to 2 do
      C.TextOut(X + Escala(10), L + Escala(6) + K * Escala(19), Linhas[K]);
  end;

begin
  C := FArea.Canvas;
  FEsquerda := Escala(86);
  FDireita := FArea.Width - Escala(96);
  Topo := Escala(40);
  Fundo := FArea.Height - Escala(34);

  Minimo := MaxDouble;
  Maximo := -MaxDouble;
  for I := 0 to High(FPontos) do
  begin
    if FPontos[I].TemPreco then Considerar(FPontos[I].Preco);
    if FPontos[I].TemCusto then Considerar(FPontos[I].Custo);
  end;

  Imagem := TBGRABitmap.Create(FArea.Width, FArea.Height,
    ColorToBGRA(ColorToRGB(Paleta.Superficie)));
  try
    if (Maximo < Minimo) or (Fundo <= Topo) or (FDireita <= FEsquerda) then
    begin
      Imagem.Draw(C, 0, 0, True);
      C.Brush.Style := bsClear;
      C.Font.Color := Paleta.TextoSuave;
      C.TextOut(Escala(24), Escala(24), 'Sem vendas deste produto no período.');
      Exit;
    end;

    { escala com folga e marcas em valores redondos }
    if Maximo - Minimo < 0.01 then
    begin
      Minimo := Minimo * 0.9;
      Maximo := Maximo * 1.1 + 0.01;
    end;
    Passo := (Maximo - Minimo) / 4;
    Base := Power(10, Floor(Log10(Passo)));
    if Passo <= Base then Passo := Base
    else if Passo <= 2 * Base then Passo := 2 * Base
    else if Passo <= 5 * Base then Passo := 5 * Base
    else Passo := 10 * Base;
    Minimo := Max(0, Floor(Minimo / Passo) * Passo);
    Maximo := Ceil(Maximo / Passo) * Passo;

    Valor := Minimo;
    while Valor <= Maximo + Passo / 2 do
    begin
      Y := PosY(Valor);
      Imagem.DrawHorizLine(FEsquerda, Y, FDireita, ColorToBGRA(ColorToRGB(Paleta.Borda)));
      Valor := Valor + Passo;
    end;
    if FSobre >= 0 then
      Imagem.DrawVertLine(PosX(FSobre), Topo, Fundo,
        ColorToBGRA(ColorToRGB(Paleta.TextoSuave)));
    Serie(True, CorCusto);
    Serie(False, CorPreco);
    Imagem.Draw(C, 0, 0, True);
  finally
    Imagem.Free;
  end;

  C.Font.Assign(Font);
  C.Font.Color := Paleta.TextoSuave;
  C.Brush.Style := bsClear;
  Valor := Minimo;
  while Valor <= Maximo + Passo / 2 do
  begin
    C.TextOut(FEsquerda - Escala(8) - C.TextWidth(Moeda(Valor)),
      PosY(Valor) - C.TextHeight('0') div 2, Moeda(Valor));
    Valor := Valor + Passo;
  end;
  Salto := Max(1, Ceil(Length(FPontos) * Escala(52) / Max(1, FDireita - FEsquerda)));
  for I := 0 to High(FPontos) do
    if (High(FPontos) - I) mod Salto = 0 then
      C.TextOut(PosX(I) - C.TextWidth(NomeMes(FPontos[I].Mes)) div 2,
        Fundo + Escala(8), NomeMes(FPontos[I].Mes));

  C.Font.Color := Paleta.Texto;
  XLeg := FEsquerda;
  Legenda('Preço médio de venda', CorPreco);
  Legenda('Custo médio', CorCusto);

  { valor mais recente de cada linha, na margem direita }
  for I := High(FPontos) downto 0 do
    if FPontos[I].TemPreco then
    begin
      C.TextOut(FDireita + Escala(10), PosY(FPontos[I].Preco) - Escala(14),
        Moeda(FPontos[I].Preco));
      Break;
    end;
  for I := High(FPontos) downto 0 do
    if FPontos[I].TemCusto then
    begin
      C.TextOut(FDireita + Escala(10), PosY(FPontos[I].Custo),
        Moeda(FPontos[I].Custo));
      Break;
    end;

  if FSobre >= 0 then Dica;
end;

procedure TfrmGraficoProduto.MouseMoveu(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  Novo: Integer;
begin
  Novo := -1;
  if (Length(FPontos) > 1) and (FDireita > FEsquerda) then
    Novo := EnsureRange(Round((X - FEsquerda) / (FDireita - FEsquerda) *
      High(FPontos)), 0, High(FPontos));
  if Novo <> FSobre then
  begin
    FSobre := Novo;
    FArea.Invalidate;
  end;
end;

procedure TfrmGraficoProduto.MouseSaiu(Sender: TObject);
begin
  FSobre := -1;
  FArea.Invalidate;
end;

procedure TfrmGraficoProduto.TeclaFormulario(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

end.
