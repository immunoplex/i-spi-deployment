# Compute tiers

i-spi-compute can be scaled in two ways, and they solve different
problems.

## More workers on one tier: throughput

One tier is one API, one Redis queue and one or more workers. Every
worker takes jobs from the same queue, so raising `replicas` on the
`i-spi-compute-worker` Deployment runs more jobs at once.

Within one worker, fits also run in parallel: the worker fits several
curve groups at the same time in child processes, each with its own
database connection. How many depends on `WORKER_CORES` and the
container’s memory limit. Set `WORKER_CORES` to the container’s CPU
limit: the worker cannot see the limit itself and would otherwise start
more processes than it has CPUs.

## Several tiers: isolation

A second tier is a complete second copy, with its own API, queue and
workers, writing to the same database. Long jobs on one tier, such as a
large simulation, then do not hold up everyday fits on the other. A
second tier also lets a new worker release run on chosen studies before
everywhere else.

I-SPI chooses the tier per project or study with the
**`compute_cluster`** setting:

- empty or `default`: the tier in `ISPI_COMPUTE_URL` /
  `ISPI_COMPUTE_API_KEY`;
- any other value, for example `sim`: the tier in
  `ISPI_COMPUTE_URL__SIM` / `ISPI_COMPUTE_API_KEY__SIM`.

The value is matched without regard to case, with `-` read as `_`, so
`sim`, `SIM` and `Sim` all select `__SIM`. A tier without its own API
key uses the default key. A value that matches no variable falls back to
the default tier, and I-SPI logs a warning. I-SPI reads these variables
when it starts.

## Adding the optional sim tier

[`k8s-manifests/i-spi-compute-sim.yml`](https://github.com/immunoplex/i-spi-deployment/blob/main/k8s-manifests/i-spi-compute-sim.yml)
is a ready second tier. It reuses the `i-spi-compute` Secret, so it has
no Secret of its own and needs no new placeholder.

1.  Apply it after `i-spi-compute.yml`:
    `sudo kubectl -n immunoplex apply -f i-spi-compute-sim.yml`
2.  In `i-spi.yml`, uncomment `ISPI_COMPUTE_URL__SIM` and
    `ISPI_COMPUTE_API_KEY__SIM`, and apply it again. I-SPI restarts with
    the new variables.
3.  In I-SPI’s settings, set `compute_cluster` to `sim` for the projects
    or studies that should use it.

## Adding a further tier

A third (or fourth) tier is the sim tier with another name. The steps
below use `llama` as the name; `llama` was the third tier on the MADI
preprod cluster, added to share one large re-fit with `sim`. Use any
name made of letters, digits and `-` or `_`.

1.  **Copy the manifest.** Copy `i-spi-compute-sim.yml` to
    `i-spi-compute-llama.yml` and rename every `i-spi-compute-sim` to
    `i-spi-compute-llama` (the Redis, API and worker Deployments, their
    Services, and `ROOT_PATH` on the API). Keep the image tags equal to
    the other tiers unless you mean to test a new release there.

2.  **Size the worker like the tier it shares work with.** Set
    `WORKER_CORES` to the worker’s CPU limit, and keep the memory limit
    at what the other tier uses. If you want two tiers to take equal
    shares of one run, give them equal limits.

3.  **Check where the worker is scheduled.** A worker with a 16 CPU
    limit that lands on a node already running another 16 CPU worker
    shares that node’s cores with it, and the extra tier then adds
    little. Look at the node with `kubectl get pods -o wide`, and
    compare the node’s CPUs with the sum of the workers’ limits.

4.  **Add the variables to `i-spi.yml`** and apply it again, so I-SPI
    restarts and reads them:

    ``` yaml
    - name: ISPI_COMPUTE_URL__LLAMA
      value: "http://i-spi-compute-llama-api:8000"
    - name: ISPI_COMPUTE_API_KEY__LLAMA
      valueFrom:
        secretKeyRef: { name: i-spi-compute, key: API_KEY }
    ```

    The suffix after `__` is matched without regard to case, so the
    setting value is `llama`. The API key variable may be left out, in
    which case the default key is used.

5.  **Behind an ingress controller, publish the tier.** If I-SPI reaches
    compute through a public URL rather than the in-cluster Service name
    (as on the MADI preprod cluster,
    `https://<host>/i-spi-compute-llama`), the tier needs three more
    things: an Ingress for `/i-spi-compute-llama` pointing at
    `i-spi-compute-llama-api:8000`, a strip-prefix middleware that
    removes `/i-spi-compute-llama` before the API sees the request, and
    a Traefik restart if the middleware is defined in a file-provider
    ConfigMap mounted with `subPath` (Kubernetes does not refresh a
    `subPath` mount, so Traefik only reads the new middleware when its
    pod restarts). Restarting Traefik interrupts every route for a few
    seconds; do it when nobody is working. The in-cluster URL in step 4
    needs none of this.

6.  **Check the tier before using it.** All three pods are `Running` and
    `READY 1/1`, and `<URL>/health` answers.

7.  **Send work to it.** Set `compute_cluster` to `llama` at the scope
    that should use it (project, study or experiment).

### Sharing one large re-fit between two tiers

All tiers write to the same database and do not know about each other,
so the split is made in the settings and has one rule: **every
experiment belongs to exactly one tier.** An experiment sent to two
tiers is fitted twice, and the later run overwrites the earlier one.

1.  List the experiments of the study with their number of curves.
2.  Set `compute_cluster` at **experiment** scope, dividing the curves
    about evenly between the two tiers. An experiment with no value runs
    on the tier chosen at a higher scope, or on the default tier.
3.  Test one mid-size experiment on each tier first. Note the run time
    and the worker’s peak memory, and check the results.
4.  In the Compute dialog choose **Whole experiment**, the engine, and
    the options the run needs. For a re-fit that removes hook (prozone)
    points from the standard curves, choose Hook handling `mask`. For
    Bayesian fits, a higher **Precision resolution** (3000 draws per
    chain instead of 1500) lowers the random part of the variation in
    the precision profile; run time rises with the number of draws,
    roughly in proportion. The frequentist engine ignores the draws
    setting, so run it first.
5.  Keep other work off the tiers during the run. A tier also serves
    everything else that is sent to it, which includes a test I-SPI if
    its jobs are routed there.
6.  Afterwards, open the diagnostics for a few curves and confirm the
    options you chose were applied (for hook handling, the caption reads
    “mask”).

To take a tier out again, remove the `compute_cluster` values that name
it, then remove its variables from `i-spi.yml` and its Deployments. A
`compute_cluster` value that names a tier I-SPI does not know falls back
to the default tier, with a warning in the I-SPI log, so an experiment
is not lost.

## Which to use

- Fits queue up and every study is equally urgent: more worker replicas,
  or larger workers.
- One kind of work should not wait behind another, or should run on
  separate hardware or a different release: a second tier.
- One very large job set that should finish sooner, and the cluster has
  spare CPUs on other nodes: a further tier, with the experiments
  divided between the tiers (see above).
