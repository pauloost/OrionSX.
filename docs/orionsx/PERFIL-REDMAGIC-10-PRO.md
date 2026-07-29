# OrionSX — perfil inicial do RedMagic 10 Pro

## Base factual

Segundo as páginas oficiais da REDMAGIC, o RedMagic 10 Pro usa Snapdragon 8
Elite, GPU Adreno, tela 2688 × 1216 com até 144 Hz e possui variante com 16 GB
de RAM. A Qualcomm identifica o Snapdragon 8 Elite da geração como SM8750.

Fontes:

- https://br.redmagic.gg/pages/redmagic-10-pro-specs
- https://eu.redmagic.gg/es/pages/redmagic-10-pro-specs/
- https://www.qualcomm.com/smartphones/products/8-series/snapdragon-8-elite-mobile-platform

## Detecção

O perfil só é ativado quando duas condições coincidem:

1. fabricante/marca/dispositivo contém `nubia` ou `redmagic`;
2. o aparelho se identifica como RedMagic 10 Pro ou informa SoC `SM8750`.

Um aparelho de outro fabricante com o mesmo SoC não recebe o perfil.

## Padrões aplicados somente na primeira instalação

- Resolução interna: 2×.
- Orientação de jogo: paisagem.
- Renderizador: Auto; o núcleo já prefere Vulkan quando detecta Adreno.
- Fila de apresentação: 2 quadros para preservar estabilidade de frame pacing.

Não são ativados automaticamente:

- underclock/overclock do Emotion Engine;
- frame skip;
- hacks agressivos de VU;
- patches widescreen;
- driver Turnip baixado de terceiros;
- cheats;
- ajustes específicos de um jogo.

O perfil não altera instalações existentes e cada opção continua editável por
jogo.
