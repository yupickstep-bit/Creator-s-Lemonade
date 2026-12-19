"""Body zones, used to tuck the body in under clothes (stops skin poking through).
0 head/neck, 1 torso, 2 upper arms, 3 forearms, 4 hands, 5 hips, 6 thighs, 7 shins, 8 feet"""
import numpy as np
def zones(V, J):
    J = {k: np.array(v) for k, v in J.items()}
    Z = np.full(len(V), 1, np.int32); y = V[:, 1]
    crotch = J["thigh_1"][1] - 0.05
    Z[y >= J["neck"][1] - 0.02] = 0
    Z[(y < J["hips"][1]) & (y >= crotch)] = 5
    Z[(y < crotch) & (y >= J["knee_1"][1])] = 6
    Z[(y < J["knee_1"][1]) & (y >= J["ankle_1"][1] + 0.03)] = 7
    Z[y < J["ankle_1"][1] + 0.03] = 8
    for s in ("1", "-1"):
        sh, el, wr = J["shoulder_" + s], J["elbow_" + s], J["wrist_" + s]
        d = wr - sh; L = np.linalg.norm(d); d /= L
        t = (V - sh) @ d / L
        dist = np.linalg.norm((V - sh) - np.outer(t * L, d), axis=1)
        arm = (t > 0.02) & (dist < 0.075) & (np.sign(V[:, 0]) == float(s)) & (np.abs(V[:, 0]) > abs(sh[0]) * 0.85)
        te = np.linalg.norm(el - sh) / L
        Z[arm & (t < te)] = 2; Z[arm & (t >= te) & (t < 1.0)] = 3; Z[arm & (t >= 1.0)] = 4
    return Z
