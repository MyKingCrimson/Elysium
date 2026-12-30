"""The sketch sheet for Lumengard: his and hers side by side."""
import sys; from sketch import *; import his, hers2
T = [('1  The bells, Asthopholes', 'Clerics who pray in sevens. He wears the bell, she the window of the High Hall. White cloth, silver steel, prayers cut in wedge writing.'),
 ('2  The furnace, Agni', 'The forges of the War Road. Cast iron, fire brick, a scorched leather apron, a cold grate. No flames: that is the First Flame’s set.'),
 ('3  The wheel, the Warden of the Way', 'Wainwrights at the North gate. Oak planks, horse harness, a cart wheel laid over the left shoulder; hers has the wagon’s canvas on hoops.'),
 ('4  The garden, Aranyi', 'Grooms and gardeners. Woven willow, furrowed cloth, wheat. He wears a browplate and collar as his horses do.'),
 ('5  The wall of names, Thanatos', 'Tablets of slate cut with the names of the dead. The lowest rows still wait.'),
 ('6  The nets, Thalasys', 'Ropemakers and fish salters. Net, cork, sailcloth, tin scales; his breast is a barrel, his helm a storm helm.'),
 ('7  The keep, the Inquisition', 'No colour and one ring. Twelve clasps, a shut iron door where the paladins carry their stone, one window.')]
C = [('Asthopholes', '#e9e6dd', '#bcc4cb'), ('Agni', '#8e3425', '#4b4a4f'), ('Warden of the Way', '#35548c', '#a07444'), ('Aranyi', '#4f7a3f', '#c99e5e'), ('Thanatos', '#4a3260', '#4a4656'), ('Thalasys', '#23766f', '#d3c8ab'), ('Inquisition', '#5c5e63', '#74767a')]
def shared(x=1046, y=78+3*886+4):
    F = 'font-family="Lora,Georgia,serif" fill="#26222a"'; L = lambda q, t, s=20, w=400, dx=0: f'<text x="{x+dx}" y="{y+q}" font-size="{s}" font-weight="{w}" {F}>{t}</text>'
    f = Fig(); reservoir(f, 3, .42)
    o = f'<rect x="{x}" y="{y}" width="1028" height="876" fill="#d9d3c6" rx="6"/>' + ''.join(L(*a) for a in ((60, 'What they share', 28, 700, 40), (330, 'The city issues all six the same small stone of the Wall, let into the breast. It is dull and unlit.', 20, 400, 40),
        (358, 'The book says it is a small reservoir that a cleric’s prayer keeps charged. The Inquisition has none.', 20, 400, 40), (386, 'No gold on any of them, no light that burns on the armour, no weapons as ornament.', 20, 400, 40), (450, 'Colours: cloth, then plate', 24, 700, 40)))
    o += f'<g transform="translate({x+120},{y+485})">{"".join(f.o)}</g>'
    for i, (n, a, b) in enumerate(C):
        q = 480+i*52; o += f'<rect x="{x+40}" y="{y+q}" width="90" height="38" fill="{a}" stroke="#1d1a20" stroke-width="2"/><rect x="{x+136}" y="{y+q}" width="90" height="38" fill="{b}" stroke="#1d1a20" stroke-width="2"/>' + L(q+26, f'{n}   {a}   {b}', 20, 400, 246)
    return o
if __name__ == '__main__':
    render([(n, t, [a[1](), b[2]()]) for (n, t), a, b in zip(T, his.SETS, hers2.SETS)], sys.argv[1], 2, title='Paladins of the six camps and the Inquisition: his and hers, sketches', black=True, scale=1.25, extra=shared())
