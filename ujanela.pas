unit uJanela;

{ Padrão visual das janelas criadas em código, igual ao restante do sistema:
  sem moldura do Windows, faixa azul de título (como no cadastro), cartões
  arredondados (como os filtros da sugestão) e botões arredondados.

  Os botões devem ter o formulário como Owner para o tema arredondá-los;
  texto com "Aplicar" recebe o estilo principal (azul). }

{$mode ObjFPC}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Forms, Controls, Graphics, ExtCtrls, StdCtrls,
  Grids, ColorSpeedButton;

const
  COR_FAIXA = TColor(13001728);  { mesma cor da barra de título principal }

function Escala(AValor: Integer): Integer;

{ Transforma o formulário numa janela do sistema e devolve a área de conteúdo. }
function MontarJanela(AForm: TForm; const ATitulo: String;
  ALargura, AAltura: Integer): TPanel;
procedure MudarTitulo(AForm: TForm; const ATitulo: String);

{ Área superior com cartão arredondado e filete azul. }
function NovoCartao(AForm: TForm; APai: TWinControl; AAltura: Integer): TPanel;
function NovoRotulo(AForm: TForm; APai: TWinControl; const ATexto: String;
  AEsquerda, ATopo: Integer): TLabel;
function NovoBotao(AForm: TForm; APai: TWinControl; const ATexto: String;
  AEsquerda, ATopo, ALargura: Integer; AClique: TNotifyEvent): TColorSpeedButton;

{ Grade de texto no estilo das grades do sistema (zebra, só linhas horizontais). }
procedure EstilizarTabela(ATabela: TStringGrid);

implementation

uses
  Windows, LCLType, uTema;

type
  { dono do desenho e dos eventos da faixa e dos cartões }
  TJanelaHook = class(TComponent)
  public
    Titulo: String;
    Faixa: TPaintBox;
    procedure PintarFaixa(Sender: TObject);
    procedure PintarCartao(Sender: TObject);
    procedure FaixaApertada(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure PintarCelula(Sender: TObject; ACol, ARow: Integer;
      ARect: TRect; AState: TGridDrawState);
  end;

function Escala(AValor: Integer): Integer;
begin
  Result := AValor * Screen.PixelsPerInch div 96;
end;

function Hook(AForm: TComponent): TJanelaHook;
var
  I: Integer;
begin
  for I := 0 to AForm.ComponentCount - 1 do
    if AForm.Components[I] is TJanelaHook then
      Exit(TJanelaHook(AForm.Components[I]));
  Result := TJanelaHook.Create(AForm);
end;

procedure TJanelaHook.PintarFaixa(Sender: TObject);
var
  PB: TPaintBox;
  C: TCanvas;
  Y: Integer;
begin
  PB := TPaintBox(Sender);
  C := PB.Canvas;
  C.Brush.Color := COR_FAIXA;
  C.FillRect(0, 0, PB.Width, PB.Height);
  C.Font.Name := 'Segoe UI';
  C.Font.Size := 10;
  C.Font.Style := [fsBold];
  C.Font.Color := clWhite;
  C.Brush.Style := bsClear;
  Y := (PB.Height - C.TextHeight('A')) div 2;
  C.TextOut(Escala(14), Y, Titulo);
  { fechar }
  C.TextOut(PB.Width - Escala(24), Y, '✕');
end;

procedure TJanelaHook.FaixaApertada(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Form: TCustomForm;
begin
  if Button <> mbLeft then Exit;
  Form := TCustomForm(Owner);
  if X >= TControl(Sender).Width - Escala(36) then
    Form.Close
  else
  begin
    ReleaseCapture;
    SendMessage(Form.Handle, WM_SYSCOMMAND, $F012, 0);  { arrasta a janela }
  end;
end;

procedure TJanelaHook.PintarCartao(Sender: TObject);
var
  PB: TPaintBox;
  C: TCanvas;
  M: Integer;
begin
  PB := TPaintBox(Sender);
  C := PB.Canvas;
  M := Escala(8);
  C.Brush.Color := Paleta.Fundo;
  C.FillRect(0, 0, PB.Width, PB.Height);
  C.Brush.Color := Paleta.Superficie;
  C.Pen.Color := Paleta.Borda;
  C.RoundRect(M, M, PB.Width - M, PB.Height - M div 2, Escala(16), Escala(16));
  C.Brush.Color := Paleta.Destaque;
  C.Pen.Color := Paleta.Destaque;
  C.RoundRect(M, M + Escala(10), M + Escala(5), PB.Height - M div 2 - Escala(10),
    Escala(5), Escala(5));
end;

procedure TJanelaHook.PintarCelula(Sender: TObject; ACol, ARow: Integer;
  ARect: TRect; AState: TGridDrawState);
var
  Tabela: TStringGrid;
  C: TCanvas;
begin
  Tabela := TStringGrid(Sender);
  C := Tabela.Canvas;
  C.Brush.Style := bsSolid;
  if ARow = 0 then C.Brush.Color := Paleta.CabecalhoFundo
  else if Odd(ARow) then C.Brush.Color := Paleta.Superficie
  else C.Brush.Color := Paleta.Zebra;
  C.FillRect(ARect);
  C.Pen.Color := Paleta.Borda;
  C.Line(ARect.Left, ARect.Bottom - 1, ARect.Right, ARect.Bottom - 1);
  if ARow = 0 then
  begin
    C.Font.Style := [fsBold];
    C.Font.Color := Paleta.CabecalhoTexto;
  end
  else
  begin
    C.Font.Style := [];
    C.Font.Color := Paleta.Texto;
  end;
  C.Brush.Style := bsClear;
  C.TextRect(ARect, ARect.Left + Escala(12),
    ARect.Top + (ARect.Bottom - ARect.Top - C.TextHeight('A')) div 2,
    Tabela.Cells[ACol, ARow]);
end;

function MontarJanela(AForm: TForm; const ATitulo: String;
  ALargura, AAltura: Integer): TPanel;
var
  H: TJanelaHook;
  Moldura: TShape;
  Faixa: TPanel;
  Area: TRect;
begin
  H := Hook(AForm);
  H.Titulo := ATitulo;
  AForm.BorderStyle := bsNone;
  AForm.Caption := ATitulo;
  AForm.Font.Name := 'Segoe UI';
  Area := Screen.WorkAreaRect;
  AForm.Width := Escala(ALargura);
  AForm.Height := Escala(AAltura);
  if AForm.Width > Area.Right - Area.Left then
    AForm.Width := Area.Right - Area.Left;
  if AForm.Height > Area.Bottom - Area.Top then
    AForm.Height := Area.Bottom - Area.Top;
  AForm.Position := poScreenCenter;
  AForm.KeyPreview := True;

  { contorno de 1 pixel, já que a janela não tem moldura }
  Moldura := TShape.Create(AForm);
  Moldura.Parent := AForm;
  Moldura.Align := alClient;
  Moldura.Brush.Style := bsClear;
  Moldura.Pen.Color := COR_FAIXA;

  Result := TPanel.Create(AForm);
  Result.Parent := AForm;
  Result.Align := alClient;
  Result.BorderSpacing.Around := 1;
  Result.BevelOuter := bvNone;

  Faixa := TPanel.Create(AForm);
  Faixa.Parent := Result;
  Faixa.Align := alTop;
  Faixa.Height := Escala(34);
  Faixa.BevelOuter := bvNone;
  H.Faixa := TPaintBox.Create(AForm);
  H.Faixa.Parent := Faixa;
  H.Faixa.Align := alClient;
  H.Faixa.OnPaint := @H.PintarFaixa;
  H.Faixa.OnMouseDown := @H.FaixaApertada;
end;

procedure MudarTitulo(AForm: TForm; const ATitulo: String);
var
  H: TJanelaHook;
begin
  H := Hook(AForm);
  H.Titulo := ATitulo;
  AForm.Caption := ATitulo;
  if Assigned(H.Faixa) then H.Faixa.Invalidate;
end;

function NovoCartao(AForm: TForm; APai: TWinControl; AAltura: Integer): TPanel;
var
  Fundo: TPaintBox;
begin
  Result := TPanel.Create(AForm);
  Result.Parent := APai;
  Result.Top := Escala(40);
  Result.Align := alTop;
  Result.Height := Escala(AAltura);
  Result.BevelOuter := bvNone;
  Fundo := TPaintBox.Create(AForm);
  Fundo.Parent := Result;
  Fundo.Align := alClient;
  Fundo.OnPaint := @Hook(AForm).PintarCartao;
end;

function NovoRotulo(AForm: TForm; APai: TWinControl; const ATexto: String;
  AEsquerda, ATopo: Integer): TLabel;
begin
  Result := TLabel.Create(AForm);
  Result.Parent := APai;
  Result.Caption := ATexto;
  Result.Left := Escala(AEsquerda);
  Result.Top := Escala(ATopo);
end;

function NovoBotao(AForm: TForm; APai: TWinControl; const ATexto: String;
  AEsquerda, ATopo, ALargura: Integer; AClique: TNotifyEvent): TColorSpeedButton;
begin
  Result := TColorSpeedButton.Create(AForm);
  Result.Parent := APai;
  Result.Caption := ATexto;
  Result.Cursor := crHandPoint;
  Result.Flat := True;
  Result.Font.Name := 'Segoe UI';
  Result.Font.Style := [fsBold];
  Result.OnClick := AClique;
  Result.SetBounds(Escala(AEsquerda), Escala(ATopo), Escala(ALargura), Escala(32));
end;

procedure EstilizarTabela(ATabela: TStringGrid);
begin
  ATabela.BorderStyle := bsNone;
  ATabela.Flat := True;
  ATabela.DefaultDrawing := False;
  ATabela.FocusRectVisible := False;
  ATabela.Options := ATabela.Options -
    [goVertLine, goHorzLine, goFixedVertLine, goFixedHorzLine, goRangeSelect];
  ATabela.Color := Paleta.Superficie;
  ATabela.DefaultRowHeight := Escala(26);
  ATabela.OnDrawCell := @Hook(ATabela.Owner).PintarCelula;
end;

end.
