#include <pipewire/pipewire.h>
#include <spa/filter-graph/filter-graph.h>
#include <spa/support/plugin.h>
#include <spa/param/audio/raw.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char **argv) {
    if (argc != 4) return 2;
    double amplitude_l = atof(argv[2]), amplitude_r = atof(argv[3]);
    pw_init(&argc, &argv);
    struct pw_main_loop *loop = pw_main_loop_new(NULL);
    if (!loop) { perror("loop"); return 3; }
    struct pw_context *ctx = pw_context_new(pw_main_loop_get_loop(loop),
        pw_properties_new(PW_KEY_CONFIG_NAME, "valora-offline.conf", NULL), 0);
    if (!ctx) { perror("context"); return 4; }
    struct pw_properties *p = pw_properties_new(
        "filter.graph", argv[1], "clock.quantum-limit", "8192",
        "filter-graph.n_inputs", "2", "filter-graph.n_outputs", "2",
        SPA_KEY_LIBRARY_NAME, "filter-graph/libspa-filter-graph", NULL);
    struct spa_handle *handle = pw_context_load_spa_handle(ctx, "filter.graph", &p->dict);
    if (!handle) { perror("filter graph"); return 5; }
    void *iface = NULL;
    if (spa_handle_get_interface(handle, SPA_TYPE_INTERFACE_FilterGraph, &iface) < 0 || !iface) return 6;
    struct spa_filter_graph *graph = iface;
    struct spa_dict_item rate_item = SPA_DICT_ITEM_INIT("audio.rate", "48000");
    struct spa_dict rate = SPA_DICT_INIT(&rate_item, 1);
    int ret = spa_filter_graph_activate(graph, &rate);
    if(ret < 0) { fprintf(stderr,"activate: %d\n",ret); return 7; }
    enum { N = 480 };
    float left[N], right[N], outl[N], outr[N];
    const void *inputs[] = { left, right };
    void *outputs[] = { outl, outr };
    double suml = 0, sumr = 0;
    for (int block=0; block<100; block++) {
        for(int i=0;i<N;i++) { double unit = sin(2 * M_PI * (i+block*N)*1000.0/48000.0); left[i] = amplitude_l * unit; right[i] = amplitude_r * unit; }
        ret = spa_filter_graph_process(graph, inputs, outputs, N);
        if(ret < 0) { fprintf(stderr,"process: %d\n",ret); return 8; }
        if(block >= 50) for(int i=0;i<N;i++){suml += outl[i]*outl[i]; sumr += outr[i]*outr[i];}
    }
    printf("RMS ratio left %.6f right %.6f\n",sqrt(suml/(N*50))*sqrt(2)/amplitude_l,sqrt(sumr/(N*50))*sqrt(2)/amplitude_r);
    spa_filter_graph_deactivate(graph);
    pw_unload_spa_handle(handle);
    pw_properties_free(p);
    pw_context_destroy(ctx);
    pw_main_loop_destroy(loop);
    pw_deinit();
}
