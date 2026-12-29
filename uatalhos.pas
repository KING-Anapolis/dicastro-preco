unit uAtalhos;

{ Tela de ajuda com os atalhos do sistema (F1). Ao criar um atalho novo,
  acrescente-o aqui. }

{$mode ObjFPC}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils, Types, Forms, Controls, Graphics, ExtCtrls, LCLType;

type

  { TfrmAtalhos }

  TfrmAtalhos = class(TForm)
  private
    procedure Pintar(Sender: TObject);
    procedure TeclaFormulario(Sender: TObject; var Key: Word;
      Shift: TShiftState);
  public
    constructor Create(AOwner: TComponent); override;
  end;

procedure MostrarAtalhos;

implementation

uses
  BGRABitmap, BGRABitmapTypes, uTema, uJanela;

const
  ATALHOS: array[0..14, 0..1] of String = (
    ('F1', 'Esta tela de atalhos'),
    ('Ctrl + A', 'Atualizar a lista de produtos ou a sugestão de compra'),
    ('Ctrl + R', 'Alerta de reajuste de preços'),
    ('Ctrl + G', 'Gráfico de custo e preço do produto selecionado'),
    ('Ctrl + T', 'Alternar tema claro / escuro'),
    ('Duplo clique no produto', 'Abrir o cadastro'),
    ('Botão direito na grade', 'Colunas, impressão, PDF e Excel'),
    ('Espaço (sugestão de compra)', 'Incluir o produto no pedido'),
    ('Backspace (sugestão de compra)', 'Retirar o produto do pedido'),
    ('Delete ou Backspace no filtro', 'Limpar o filtro selecionado'),
    ('Busca com %', '%café% contém  |  %café termina com  |  ca%fé'),
    ('F12 (cadastro)', 'Salvar'),
    ('Esc (cadastro)', 'Cancelar'),
    ('Markup % (cadastro)', 'Digite e tecle Enter para calcular o preço de venda'),
    ('Esc (reajuste, gráfico, atalhos)', 'Fechar a tela'));

procedure MostrarAtalhos;
var
  Tela: TfrmAtalhos;
begin
  Tela := TfrmAtalhos.Create(nil);
  try
    Tela.ShowModal;
  finally
    Tela.Free;
  end;
end;

constructor TfrmAtalhos.Create(AOwner: TComponent);
var
  Corpo: TPanel;
  Area: TPaintBox;
begin
  inherited CreateNew(AOwner);
  Corpo := MontarJanela(Self, 'Atalhos do sistema', 780,
    34 + 24 + Length(ATALHOS) * 32);
  OnKeyDown := @TeclaFormulario;
  Area := TPaintBox.Create(Self);
  Area.Parent := Corpo;
  Area.Align := alClient;
  Area.OnPaint := @Pintar;
end;

{ cada atalho aparece como uma "tecla" ao lado da explicação }
procedure TfrmAtalhos.Pintar(Sender: TObject);
var
  Area: TPaintBox;
  Imagem: TBGRABitmap;
  C: TCanvas;
  I, Topo, Linha, Largura: Integer;
begin
  Area := TPaintBox(Sender);
  C := Area.Canvas;
  C.Font.Name := 'Segoe UI';
  C.Font.Size := 9;
  C.Font.Style := [fsBold];
  Linha := Escala(32);
  Imagem := TBGRABitmap.Create(Area.Width, Area.Height,
    ColorToBGRA(ColorToRGB(Paleta.Fundo)));
  try
    Imagem.FillRoundRectAntialias(Escala(10), Escala(6), Area.Width - Escala(10),
      Area.Height - Escala(6), Escala(10), Escala(10),
      ColorToBGRA(ColorToRGB(Paleta.Superficie)));
    for I := 0 to High(ATALHOS) do
    begin
      Topo := Escala(12) + I * Linha;
      if I > 0 then
        Imagem.DrawHorizLine(Escala(24), Topo, Area.Width - Escala(24),
          ColorToBGRA(ColorToRGB(Paleta.Borda)));
      Largura := C.TextWidth(ATALHOS[I, 0]) + Escala(20);
      Imagem.FillRoundRectAntialias(Escala(24), Topo + Escala(5),
        Escala(24) + Largura, Topo + Linha - Escala(5), Escala(7), Escala(7),
        ColorToBGRA(ColorToRGB(Paleta.Selecao)));
    end;
    Imagem.Draw(C, 0, 0, True);
  finally
    Imagem.Free;
  end;
  C.Brush.Style := bsClear;
  for I := 0 to High(ATALHOS) do
  begin
    Topo := Escala(12) + I * Linha + (Linha - C.TextHeight('A')) div 2;
    C.Font.Style := [fsBold];
    C.Font.Color := Paleta.Texto;
    C.TextOut(Escala(34), Topo, ATALHOS[I, 0]);
    C.Font.Style := [];
    C.TextOut(Escala(300), Topo, ATALHOS[I, 1]);
  end;
end;

procedure TfrmAtalhos.TeclaFormulario(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) or (Key = VK_F1) then
  begin
    Key := 0;
    Close;
  end;
end;

end.
