# Projeto Bazooka — Proposta Inicial

> Documento preservado como referência do escopo original.

## 1. Visão geral

Bazooka é um jogo mobile 2D do gênero Endless Runner, originalmente idealizado em 2019.

O projeto foi iniciado naquela época utilizando Unity, mas acabou sendo interrompido antes de sua conclusão.

Agora, a proposta é reconstruir o jogo do zero, aproveitando os sprites e materiais gráficos originais desenvolvidos em 2019.

O objetivo é desenvolver um jogo divertido, leve, otimizado para dispositivos móveis e com possibilidade de publicação na Google Play Store e Apple App Store.

## 2. Tecnologias e ferramentas

A stack tecnológica escolhida inicialmente será:

- **Engine:** Godot 4.
- **Linguagem:** GDScript.
- **Assistente de desenvolvimento:** OpenCode Go.
- **Versionamento:** Git + GitHub.
- **Plataformas:** Android e iOS.
- **Distribuição Android:** Google Play Store.
- **Distribuição iOS:** Apple App Store (futuramente).

A preferência é utilizar ferramentas gratuitas ou open source sempre que possível.

## 3. Características do jogo

- Gênero: 2D Endless Runner.
- Orientação: Horizontal (Landscape).
- Proporção de referência: 16:9.
- Controles: Gestos na tela (Swipe).
- Plataforma inicial: Android.
- Plataforma futura: iOS.
- Arte: Aproveitamento dos sprites originais de 2019.

O jogo deverá possuir uma estrutura simples, com gameplay contínuo, obstáculos, sistema de pontuação e possibilidade de estabelecer recordes.

Os detalhes das mecânicas ainda deverão ser definidos durante o planejamento.

## 4. Objetivos do desenvolvimento

O desenvolvimento deverá priorizar:

1. Reaproveitamento dos assets originais.
2. Código organizado, modular e de fácil manutenção.
3. Boa performance em dispositivos móveis.
4. Interface adaptável a diferentes resoluções.
5. Compatibilidade com Android e iOS.
6. Facilidade de geração de builds para publicação nas lojas.
7. Arquitetura que permita adicionar novas funcionalidades futuramente.

## 5. Escopo inicial

A primeira versão deverá priorizar um MVP (Minimum Viable Product), contendo:

- Menu principal.
- Personagem controlável.
- Sistema de movimentação.
- Animações do personagem.
- Cenário com movimentação contínua.
- Geração de obstáculos.
- Sistema de colisões.
- Sistema de pontuação.
- Tela de Game Over.
- Opção de reiniciar a partida.
- Salvamento local do recorde.

Funcionalidades adicionais, como moedas, skins, loja, anúncios e rankings online, ficam fora do escopo inicial.

## 6. Organização do projeto

O projeto deverá possuir uma estrutura organizada de diretórios, separando:

- Assets gráficos.
- Animações.
- Áudios.
- Cenas.
- Scripts.
- Prefabs ou cenas reutilizáveis.
- Documentação.

Também deverá ser utilizado Git para versionamento e preservação do histórico de desenvolvimento.

## 7. Orientações para o desenvolvimento

Antes de iniciar a implementação, analise a proposta e ajude a estruturar o projeto.

Não implemente todas as funcionalidades de uma só vez.

O desenvolvimento deverá acontecer por etapas, começando pela organização do ambiente, análise dos assets existentes e criação de um protótipo jogável.

Priorize soluções simples, eficientes e compatíveis com as ferramentas escolhidas.

Sempre explique decisões técnicas importantes e mantenha a documentação do projeto atualizada.

## 8. Objetivo final

Entregar um jogo 2D Endless Runner chamado Bazooka, desenvolvido em Godot 4, inicialmente para Android, com arquitetura preparada para uma futura versão iOS.

O foco é concluir um jogo funcional, divertido, otimizado e pronto para publicação comercial nas lojas de aplicativos.
